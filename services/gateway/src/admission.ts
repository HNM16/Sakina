import type { IncomingMessage } from "node:http";
import { clientAddress, isPrivateAddress, networkOf } from "@sakina/core";

/**
 * How many sockets one client may hold open before saying who they are.
 *
 * A socket costs memory and a file descriptor from the moment it opens, and
 * until `hello` there is no account to hold responsible, so the address is.
 * Shared addresses (CGNAT, a university) are normal here: the ceiling is on
 * handshakes in progress, not on connected users.
 *
 * `proxies` is TRUST_PROXY, read exactly as the API reads it.
 */
export function createDoor(proxies: number, maxPendingPerClient: number) {
  const pending = new Map<string, number>();

  /** Returns how to leave the doorway, or null when it is full for this client. */
  return function enter(request: IncomingMessage): (() => void) | null {
    const remote = request.socket.remoteAddress ?? "";
    const forwarded = request.headers["x-forwarded-for"];

    // A forwarding header from our own network while no proxy is configured
    // means everyone arrives as the proxy: counting that would shut out all.
    if (proxies === 0 && forwarded !== undefined && isPrivateAddress(remote)) return () => {};

    const client = networkOf(clientAddress(remote, forwarded, proxies));
    const held = pending.get(client) ?? 0;
    if (held >= maxPendingPerClient) return null;
    pending.set(client, held + 1);

    let inside = true;
    return () => {
      if (!inside) return;
      inside = false;
      const left = (pending.get(client) ?? 1) - 1;
      if (left > 0) pending.set(client, left);
      else pending.delete(client);
    };
  };
}
