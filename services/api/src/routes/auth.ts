import type { FastifyInstance, FastifyRequest } from "fastify";
import {
  ACCESS_TOKEN_TTL_SECONDS,
  canonicalizeEmail,
  canonicalizePhone,
  cleanDeviceName,
  DomainError,
  enqueueSignInNotice,
  hashIp,
  isPrivateAddress,
  issueOtp,
  networkOf,
  photosRepo,
  proveOtp,
  publishFanout,
  publishSessionsChanged,
  returnLimit,
  takeLimit,
  bansRepo,
  sessionsRepo,
  signupRepo,
  usersRepo,
  type CodeUse,
  type IdentityKind,
  type Limit,
} from "@sakina/core";
import {
  OtpRequestBody,
  OtpVerifyBody,
  RefreshBody,
  type IdentityInput,
  type PublicUser,
} from "@sakina/protocol";
import { requireAuth, type AppContext } from "../app.js";

/**
 * Codes issued in this process, newest last, for the dev inbox below.
 * In-memory and capped — it must never become a durable record of live codes.
 */
const devInbox: Array<{ identity: string; code: string; issued_at: number }> = [];
const DEV_INBOX_LIMIT = 20;

function canonicalize(ctx: AppContext, identity: IdentityInput) {
  return identity.kind === "email"
    ? canonicalizeEmail(identity.value, {
        extraDisposableDomains: ctx.disposableDomains,
        allowedDomains: ctx.allowedEmailDomains,
      })
    : canonicalizePhone(identity.value);
}

export function clientIpHash(ctx: AppContext, req: FastifyRequest): string | null {
  const ip = req.ip;
  return ip ? hashIp(networkOf(ip), ctx.env.OTP_PEPPER) : null;
}

/**
 * Whether dev mode may show this caller a code: an address on this machine or
 * its own network. A forwarding header that we were not told to trust means a
 * proxy is in front and the socket address says nothing about the caller.
 */
function isLocalCaller(ctx: AppContext, req: FastifyRequest): boolean {
  const forwarded = req.headers["x-forwarded-for"] ?? req.headers.forwarded ?? req.headers["x-real-ip"];
  if (ctx.env.TRUST_PROXY === 0 && forwarded !== undefined) return false;
  return isPrivateAddress(req.ip);
}

/**
 * A reserved identity has no code row to count guesses on, and its code never
 * changes, so wrong guesses are counted here: a few per network, and a ceiling
 * over all of them.
 */
export function reservedGuessLimits(canonical: string, ipHash: string | null): Limit[] {
  return [
    { key: `reserved:${canonical}:${ipHash ?? ""}`, max: 10, windowSeconds: 3600 },
    { key: `reserved:${canonical}`, max: 100, windowSeconds: 3600 },
  ];
}

/**
 * Invite codes one address, and one network, may be wrong about in an hour. Many
 * homes share one operator address, so that one is wide.
 */
function inviteTryLimits(canonical: string, ipHash: string | null): Limit[] {
  return [
    { key: `invite-try:${canonical}`, max: 10, windowSeconds: 3600 },
    { key: `invite-try-net:${ipHash ?? ""}`, max: 100, windowSeconds: 3600 },
  ];
}

/**
 * Sends an issued code to its address, and gives the answer the phone gets. The
 * answer is the same for every address, so that it says nothing about who has an
 * account.
 */
export async function deliverCode(
  ctx: AppContext,
  req: FastifyRequest,
  issued: {
    kind: IdentityKind;
    value: string;
    canonical: string;
    code: string;
    isTestIdentity: boolean;
    locale: string | undefined;
    use?: CodeUse | undefined;
  },
) {
  const { kind, value, canonical, code, isTestIdentity } = issued;
  // A reserved identity has a fixed code the caller already knows; delivering
  // it would be a wasted message to an address that may not exist.
  if (!isTestIdentity) {
    try {
      if (kind === "email") {
        await ctx.email.sendOtp(value, code, issued.locale, issued.use);
      } else {
        await ctx.sms.sendOtp(value, code);
      }
    } catch (err) {
      req.log.error({ err, kind }, "otp delivery failed");
      if (!ctx.env.OTP_DEV_MODE) {
        throw new DomainError("internal", "could not deliver verification code");
      }
    }
  }

  const showCode = ctx.env.OTP_DEV_MODE && isLocalCaller(ctx, req);
  if (ctx.env.OTP_DEV_MODE) {
    devInbox.push({ identity: canonical, code, issued_at: Date.now() });
    if (devInbox.length > DEV_INBOX_LIMIT) devInbox.shift();
  }

  // The same for every address, so that the phone can start its clock.
  const wait = ctx.env.OTP_RESEND_COOLDOWN_SECONDS;
  return {
    expires_in: 600,
    ...(wait > 0 ? { resend_after: wait } : {}),
    ...(showCode ? { dev_code: code } : {}),
  };
}

export function registerAuthRoutes(app: FastifyInstance, ctx: AppContext): void {
  /**
   * Tells the account's other phones of this sign-in: a frame to those that are
   * connected, a notification to the rest.
   */
  async function tellOtherDevices(userId: string, deviceId: string): Promise<void> {
    const devices = await usersRepo.listDevices(ctx.db, userId);
    const mine = devices.find((d) => d.id === deviceId.toLowerCase());
    if (!mine || devices.length < 2) return;
    await publishFanout(ctx.redis, {
      user_ids: [userId],
      frame: { t: "new_sign_in", d: usersRepo.toDeviceSummary(mine) },
      exclude_device_id: mine.id,
    });
    await enqueueSignInNotice(ctx.redis, {
      user_id: userId,
      device_id: mine.id,
      handle: mine.handle,
      queued_at: Date.now(),
    });
  }

  app.post("/otp/request", async (req, reply) => {
    const body = OtpRequestBody.parse(req.body);
    const { kind, value } = body.identity;
    const { canonical } = canonicalize(ctx, body.identity);

    // Every accepted request can cost an email or an SMS.
    await takeLimit(
      ctx.redis,
      [
        {
          key: `otp-request:${clientIpHash(ctx, req) ?? ""}`,
          max: ctx.env.OTP_REQUESTS_PER_IP_PER_HOUR,
          windowSeconds: 3600,
        },
      ],
      "too many code requests from this network; try again later",
    );

    const { code, isTestIdentity } = await issueOtp(ctx.db, kind, canonical, ctx.env.OTP_PEPPER, {
      testIdentities: ctx.testIdentities,
      resendCooldownSeconds: ctx.env.OTP_RESEND_COOLDOWN_SECONDS,
    });

    return reply.send(
      await deliverCode(ctx, req, {
        kind,
        value,
        canonical,
        code,
        isTestIdentity,
        locale: body.locale,
      }),
    );
  });

  /**
   * Reads back recently issued codes. Exists for the case the response body
   * cannot cover: testing on a real handset, where the app consumes the JSON
   * and you never see it. Registered only when OTP_DEV_MODE is on, and that
   * cannot be on in production — so in production this route does not exist at
   * all, rather than existing and being guarded.
   */
  if (ctx.env.OTP_DEV_MODE) {
    app.get("/dev/inbox", async (req, reply) => {
      if (!isLocalCaller(ctx, req)) throw new DomainError("not_found", "not found");
      return reply.send({ codes: [...devInbox].reverse() });
    });
  }

  /**
   * Refuses an invite code that could not make this account, before anything is
   * spent. Only refused ones count against the tries.
   */
  async function checkInvite(typed: string | undefined, canonical: string, ipHash: string | null) {
    if (!typed) throw signupRepo.refuseInvite("required");
    const limits = inviteTryLimits(canonical, ipHash);
    await takeLimit(ctx.redis, limits, "too many invite codes tried; try again later");
    await signupRepo.checkInvite(ctx.db, typed);
    await returnLimit(ctx.redis, limits);
  }

  /** Who made the code this account came with, as it may see them. */
  async function inviter(viewerId: string): Promise<PublicUser | undefined> {
    const user = await signupRepo.inviterOf(ctx.db, viewerId);
    if (!user) return undefined;
    const photo = (await photosRepo.visiblePhotos(ctx.db, viewerId, [user.id])).has(user.id);
    return usersRepo.toPublicUser(user, photo);
  }

  app.post("/otp/verify", async (req, reply) => {
    const body = OtpVerifyBody.parse(req.body);
    const { kind, value } = body.identity;
    const { canonical } = canonicalize(ctx, body.identity);

    const signupCtx = {
      deviceId: body.device.device_id,
      ipHash: clientIpHash(ctx, req),
      canonical,
    };

    const guessLimits = ctx.testIdentities.has(canonical)
      ? reservedGuessLimits(canonical, signupCtx.ipHash)
      : [];
    await takeLimit(ctx.redis, guessLimits, "too many attempts; try again later");

    // Checked here and used further down, with what it is used for.
    const proof = await proveOtp(ctx.db, kind, canonical, body.code, ctx.env.OTP_PEPPER, {
      testIdentities: ctx.testIdentities,
      deviceId: body.device.device_id,
    });
    await returnLimit(ctx.redis, guessLimits);

    const known = await usersRepo.findByIdentity(ctx.db, kind, canonical);

    // Bans are checked before anything else, and the device is checked before
    // the account — the whole point is the case where the address is brand new
    // and only the hardware is recognised.
    await bansRepo.assertNotBanned(ctx.db, {
      userId: known?.id,
      platform: body.device.platform,
      fingerprint: body.device.attestation?.value,
      pepper: ctx.env.OTP_PEPPER,
    });

    // Only a signup is limited or needs an invite. Someone signing back in on a
    // new handset, or a family sharing one, must not be blocked by a limit meant
    // for account farming. All of it is settled where the account is created, so
    // a refused signup leaves no account behind and the code unused.
    const createAccount = async () => {
      if (ctx.signupLimits.requireInvite) {
        await checkInvite(body.invite_code, canonical, signupCtx.ipHash);
      }
      return usersRepo.resolveIdentity(ctx.db, { kind, value, canonical }, async (tx, userId) => {
        await proof.spend(tx);
        await signupRepo.lockSignup(tx, signupCtx);
        await signupRepo.assertSignupAllowed(tx, signupCtx, ctx.signupLimits);
        if (ctx.signupLimits.requireInvite) {
          await signupRepo.redeemInvite(tx, body.invite_code!, userId);
        }
        await signupRepo.recordSignup(tx, signupCtx, true);
      });
    };

    if (known) await proof.spend(ctx.db);
    const { user, isNewUser } = known
      ? { user: known, isNewUser: false }
      : await createAccount().catch(async (err: unknown) => {
          // The address is proven: it waits while a better invite is looked for.
          if (ctx.signupLimits.requireInvite) await proof.hold();
          throw err;
        });
    // Somebody else made the account a moment ago: signing in uses the code too.
    if (!known && !isNewUser) await proof.spend(ctx.db);

    await usersRepo.upsertDevice(ctx.db, {
      deviceId: body.device.device_id,
      userId: user.id,
      platform: body.device.platform,
      // Read by the account's other devices, and by one this device signs out.
      name: cleanDeviceName(body.device.name),
      pushToken: body.device.push_token,
      locale: body.device.locale,
    });

    // Recorded after the account resolves, so the (device, account) edge exists
    // for ban propagation later. A device with no attestation simply has no
    // edge — it is not a reason to refuse the sign-in.
    if (body.device.attestation) {
      await bansRepo.recordFingerprint(
        ctx.db,
        {
          platform: body.device.platform,
          value: body.device.attestation.value,
          source: body.device.attestation.source,
          attested: body.device.attestation.integrity_token !== undefined,
        },
        user.id,
        ctx.env.OTP_PEPPER,
      );
      // Asked again now that a ban on the device would also reach this account.
      await bansRepo.assertNotBanned(ctx.db, {
        platform: body.device.platform,
        fingerprint: body.device.attestation.value,
        pepper: ctx.env.OTP_PEPPER,
      });
    }

    const refreshToken = await sessionsRepo.createSession(ctx.db, user.id, body.device.device_id);
    // Signed in by now, so a failure to tell the others is only logged.
    void tellOtherDevices(user.id, body.device.device_id).catch((err: unknown) => {
      req.log.warn({ err }, "could not announce a sign-in");
    });
    const accessToken = await ctx.signer.signAccessToken({
      sub: user.id,
      did: body.device.device_id,
    });

    // Until they have given a name, so also at a sign-in that follows a lost answer.
    const invitedBy = user.nameSetAt === null ? await inviter(user.id) : undefined;
    return reply.send({
      user: usersRepo.toPublicUser(user, true),
      tokens: {
        access_token: accessToken,
        refresh_token: refreshToken,
        expires_in: ACCESS_TOKEN_TTL_SECONDS,
      },
      is_new_user: isNewUser,
      ...(invitedBy ? { invited_by: invitedBy } : {}),
    });
  });

  app.post("/refresh", async (req, reply) => {
    const body = RefreshBody.parse(req.body);
    // A phone refused anywhere comes here next, so only here is it told why.
    const rotated = await sessionsRepo
      .rotateSession(ctx.db, body.refresh_token, ctx.env.JWT_SECRET)
      .catch(async (err: unknown) => {
        if (!(err instanceof DomainError) || err.code !== "unauthorized") throw err;
        const why = await sessionsRepo.whyEnded(ctx.db, body.refresh_token);
        throw why ? new DomainError(err.code, err.message, { ...why }) : err;
      });

    const accessToken = await ctx.signer.signAccessToken({
      sub: rotated.userId,
      did: rotated.deviceId,
    });

    return reply.send({
      access_token: accessToken,
      refresh_token: rotated.refreshToken,
      expires_in: ACCESS_TOKEN_TTL_SECONDS,
    });
  });

  app.post("/logout", async (req, reply) => {
    const body = RefreshBody.safeParse(req.body);
    if (!body.success) throw new DomainError("bad_request", "refresh_token required");

    const rotated = await sessionsRepo.rotateSession(
      ctx.db,
      body.data.refresh_token,
      ctx.env.JWT_SECRET,
    );
    await usersRepo.retireDevice(ctx.db, rotated.userId, rotated.deviceId, rotated.deviceId);
    // Closes the open socket now; the heartbeat is the fallback, so the answer
    // does not wait for Redis.
    void publishSessionsChanged(ctx.redis, [rotated.userId]).catch((err: unknown) => {
      req.log.error({ err }, "could not announce ended sessions");
    });

    return reply.status(204).send();
  });

  /**
   * Every member has one invitation with a few uses. That is the growth loop and
   * the abuse limit at the same time: joining requires someone already inside to
   * spend one of theirs.
   */
  app.post("/invites", async (req, reply) => {
    const { userId } = await requireAuth(ctx, req);
    const invite = await signupRepo.memberInvite(ctx.db, userId, ctx.env.INVITES_PER_USER);
    return reply.status(201).send({ code: invite.code, remaining_uses: invite.remainingUses });
  });

  app.get("/invites", async (req, reply) => {
    const { userId } = await requireAuth(ctx, req);
    const invites = await signupRepo.listInvitesCreatedBy(ctx.db, userId);

    return reply.send({
      invites: invites.map((invite) => ({
        code: invite.code,
        remaining_uses: invite.remainingUses,
        note: invite.note,
        created_at: invite.createdAt.getTime(),
      })),
    });
  });
}
