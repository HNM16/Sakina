import type { Redis } from "ioredis";
import { isIPv4, isIPv6 } from "node:net";
import { DomainError } from "./errors.js";

/**
 * Counters with a lifetime, shared by every API process.
 *
 * A counter is taken *before* the thing it limits is done, so requests arriving
 * together cannot all slip under it.
 */
const PREFIX = "sakina:limit:";

export interface Limit {
  key: string;
  max: number;
  windowSeconds: number;
}

/** Redis went away. A command now would wait for it to come back, however long. */
function isAway(redis: Redis): boolean {
  return ["close", "reconnecting", "end"].includes(redis.status);
}

/**
 * Counts one use against every limit, and throws if any of them is over. What
 * cannot be counted is refused.
 */
export async function takeLimit(redis: Redis, limits: Limit[], message: string): Promise<void> {
  for (const limit of limits) {
    if (isAway(redis)) throw new DomainError("internal", "not available right now; try again later");
    const key = PREFIX + limit.key;
    const results = await redis
      .multi()
      .set(key, 0, "EX", limit.windowSeconds, "NX")
      .incr(key)
      .exec();
    const used = Number(results?.[1]?.[1] ?? Number.POSITIVE_INFINITY);
    if (used > limit.max) throw new DomainError("rate_limited", message);
  }
}

const TAKE_MANY = `
  local used = tonumber(redis.call("get", KEYS[1]) or "0")
  local amount, max = tonumber(ARGV[1]), tonumber(ARGV[2])
  if used + amount > max then return { 0, max - used, redis.call("ttl", KEYS[1]) } end
  if redis.call("incrby", KEYS[1], amount) == amount then redis.call("expire", KEYS[1], ARGV[3]) end
  return { 1, max - used - amount, 0 }
`;

/**
 * Counts `amount` uses at once, all of them or none. A refusal says how many are
 * `left` and, in `retry_after`, the seconds until the count starts again. Give
 * them back with [giveBackLimit] when what they were taken for is not done.
 */
export async function takeMany(
  redis: Redis,
  limit: Limit,
  amount: number,
  message: string,
): Promise<void> {
  if (amount <= 0) return;
  if (isAway(redis)) throw new DomainError("internal", "not available right now; try again later");
  const [taken, left, ttl] = (await redis.eval(
    TAKE_MANY,
    1,
    PREFIX + limit.key,
    amount,
    limit.max,
    limit.windowSeconds,
  )) as [number, number, number];
  if (taken === 1) return;
  throw new DomainError("rate_limited", message, {
    // No count running means the request asked for more than a whole window.
    retry_after: ttl > 0 ? ttl : limit.windowSeconds,
    left: Math.max(0, left),
  });
}

export async function giveBackLimit(redis: Redis, key: string, amount: number): Promise<void> {
  if (amount > 0) await giveBack(redis, PREFIX + key, amount);
}

const GIVE_BACK = `
  if redis.call("exists", KEYS[1]) == 1 then redis.call("decrby", KEYS[1], ARGV[1]) end
`;

/**
 * Takes `amount` off a counter that is still running. One whose window has ended
 * is left alone: a counter made here would have no lifetime.
 */
export async function giveBack(redis: Redis, key: string, amount: number): Promise<void> {
  await redis.eval(GIVE_BACK, 1, key, amount);
}

/** Gives a use back, for limits that are meant to count only failures. */
export async function returnLimit(redis: Redis, limits: Limit[]): Promise<void> {
  for (const limit of limits) await giveBack(redis, PREFIX + limit.key, 1);
}

/**
 * The address a limit is counted against. One IPv6 subscriber is handed a whole
 * /64, so that is the unit; an IPv4 address mapped into IPv6 counts as IPv4.
 */
export function networkOf(ip: string): string {
  const mapped = /^::ffff:(\d+\.\d+\.\d+\.\d+)$/i.exec(ip);
  if (mapped) return mapped[1]!;
  if (!isIPv6(ip)) return ip;

  const [head = "", tail] = ip.split("%")[0]!.split("::");
  const front = head ? head.split(":") : [];
  const back = tail ? tail.split(":") : [];
  const groups = [...front, ...Array(Math.max(0, 8 - front.length - back.length)).fill("0"), ...back];
  return `${groups
    .slice(0, 4)
    .map((g) => parseInt(g, 16).toString(16))
    .join(":")}::/64`;
}

/**
 * What a log may say about where a request came from: the network, never the
 * address. Coarser than what the limits count.
 */
export function networkForLog(ip: string): string {
  const network = networkOf(ip);
  if (isIPv4(network)) return `${network.split(".").slice(0, 3).join(".")}.0/24`;
  if (isIPv6(ip)) return `${network.split(":").slice(0, 3).join(":")}::/48`;
  return ip;
}

/**
 * What a log may say about the address asked for. A signed media URL is a
 * credential for as long as it lives, and so is the token in a person's link:
 * neither is written, however the address around it is spelled. Nor is an
 * @name that was looked up.
 */
export function urlForLog(url: string): string {
  let plain: string;
  try {
    plain = decodeURI(url);
  } catch {
    return "-";
  }
  return plain.replace(/([?&]sig=)[^&]*/gi, "$1-").replace(/((?:links|names)[/?%]).*/is, "$1-");
}

const PRIVATE = /^(::1$|f[cd][0-9a-f]{2}:|fe80:|(::ffff:)?(127\.|10\.|192\.168\.|169\.254\.|172\.(1[6-9]|2\d|3[01])\.))/i;

/** An address on this machine or its own network. */
export function isPrivateAddress(ip: string): boolean {
  return PRIVATE.test(ip);
}

/**
 * Whether the address at `hop` (0 is the connection itself) is one of our
 * proxies, when TRUST_PROXY says `proxies` sit in front. `X-Forwarded-For` is
 * text a caller can write, so it is read only on a connection from our own
 * network, which is where a reverse proxy connects from.
 */
export function isOwnProxy(address: string, hop: number, proxies: number): boolean {
  return hop < proxies && (hop > 0 || isPrivateAddress(address));
}

/** The caller behind our proxies: what the limits count. */
export function clientAddress(
  remote: string,
  forwardedFor: string | string[] | undefined,
  proxies: number,
): string {
  const hops = String(forwardedFor ?? "")
    .split(",")
    .map((h) => h.trim())
    .filter(Boolean);
  let address = remote;
  for (let hop = 0; isOwnProxy(address, hop, proxies) && hops.length > 0; hop++) {
    address = hops.pop()!;
  }
  return address;
}
