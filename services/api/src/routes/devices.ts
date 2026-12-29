import type { FastifyInstance, FastifyRequest } from "fastify";
import { z } from "zod";
import {
  DomainError,
  issueOtp,
  publishSessionsChanged,
  returnLimit,
  takeLimit,
  usersRepo,
  verifyOtp,
} from "@sakina/core";
import { PushTokenBody, SignOutBody, SignOutCodeBody } from "@sakina/protocol";
import { requireAuth, type AppContext } from "../app.js";
import { clientIpHash, deliverCode, reservedGuessLimits } from "./auth.js";

export function registerDeviceRoutes(app: FastifyInstance, ctx: AppContext): void {
  /** Where the account's codes go: its email, or else its phone number. */
  async function codeAddress(userId: string) {
    const all = await usersRepo.listIdentities(ctx.db, userId);
    const identity = all.find((i) => i.kind === "email") ?? all[0];
    if (!identity) throw new DomainError("forbidden", "this account has no address for a code");
    return identity;
  }

  /**
   * Checks the code a phone gave with a sign-out. True when one was needed and
   * was right; a code that is not needed is left unused.
   */
  async function proveSignOut(
    req: FastifyRequest,
    userId: string,
    deviceId: string,
    target: string | "others",
  ): Promise<boolean> {
    const { code } = SignOutBody.parse(req.body ?? {});
    if (!code || !(await usersRepo.signOutNeedsCode(ctx.db, userId, deviceId, target))) {
      return false;
    }
    const { kind, canonical } = await codeAddress(userId);
    const guessLimits = ctx.testIdentities.has(canonical)
      ? reservedGuessLimits(canonical, clientIpHash(ctx, req))
      : [];
    await takeLimit(ctx.redis, guessLimits, "too many attempts; try again later");
    try {
      await verifyOtp(ctx.db, kind, canonical, code, ctx.env.OTP_PEPPER, {
        testIdentities: ctx.testIdentities,
        purpose: { name: "sign_out", deviceId },
      });
    } catch (err) {
      // Not `unauthorized`, which a phone reads as its own sign-in being over.
      if (err instanceof DomainError && err.code === "unauthorized") {
        throw new DomainError("code_required", err.message);
      }
      throw err;
    }
    await returnLimit(ctx.redis, guessLimits);
    return true;
  }

  /**
   * Sends the code that lets a phone signed in less than a day ago sign out the
   * ones that were there before it. It counts in the limits of sign-in codes.
   */
  app.post("/devices/code", async (req, reply) => {
    const { userId, deviceId } = await requireAuth(ctx, req);
    const body = SignOutCodeBody.parse(req.body ?? {});
    const { kind, value, canonical } = await codeAddress(userId);
    const { code, isTestIdentity } = await issueOtp(ctx.db, kind, canonical, ctx.env.OTP_PEPPER, {
      testIdentities: ctx.testIdentities,
      resendCooldownSeconds: ctx.env.OTP_RESEND_COOLDOWN_SECONDS,
      purpose: { name: "sign_out", deviceId },
    });
    const mine = (await usersRepo.listDevices(ctx.db, userId)).find((d) => d.id === deviceId);
    return reply.send(
      await deliverCode(ctx, req, {
        kind,
        value,
        canonical,
        code,
        isTestIdentity,
        locale: body.locale ?? mine?.locale ?? undefined,
        use: "sign_out",
      }),
    );
  });

  /**
   * Called once the OS hands the app a push token — after the user grants
   * notification permission, and again whenever the platform rotates it.
   * Tokens rotate more often than people expect: reinstalls, restores from
   * backup, some OS updates.
   */
  app.post("/devices/push-token", async (req, reply) => {
    const { userId, deviceId } = await requireAuth(ctx, req);
    const body = PushTokenBody.parse(req.body);

    // Scoped to the caller's own device — a token can only ever be attached to
    // the device the access token was issued for.
    if (body.device_id !== deviceId) {
      return reply
        .status(403)
        .send({ error: { code: "forbidden", message: "token must be for the calling device" } });
    }

    await usersRepo.setPushToken(ctx.db, {
      deviceId,
      userId,
      token: body.token,
      provider: body.provider,
      locale: body.locale,
    });

    return reply.status(204).send();
  });

  /** Signs out every device of the account but this one. */
  app.delete("/devices/others", async (req, reply) => {
    const { userId, deviceId } = await requireAuth(ctx, req);
    const proven = await proveSignOut(req, userId, deviceId, "others");
    await usersRepo.retireOtherDevices(ctx.db, userId, deviceId, proven);
    void publishSessionsChanged(ctx.redis, [userId]).catch((err: unknown) => {
      req.log.error({ err }, "could not announce ended sessions");
    });
    return reply.status(204).send();
  });

  /**
   * Signs one of your devices out from another: a lost or sold phone stops
   * working at once. The ids are the ones `GET /v1/me` lists.
   */
  app.delete("/devices/:id", async (req, reply) => {
    const { userId, deviceId } = await requireAuth(ctx, req);
    const { id } = z.object({ id: z.string().uuid() }).parse(req.params);
    const target = await usersRepo.findDeviceId(ctx.db, userId, id);
    const proven =
      target !== null &&
      target !== deviceId.toLowerCase() &&
      (await proveSignOut(req, userId, deviceId, target));
    if (!target || !(await usersRepo.retireDevice(ctx.db, userId, target, deviceId, proven))) {
      throw new DomainError("not_found", "device not found");
    }
    // Closes that phone's socket now; the heartbeat is the fallback, so the
    // answer does not wait for Redis.
    void publishSessionsChanged(ctx.redis, [userId]).catch((err: unknown) => {
      req.log.error({ err }, "could not announce ended sessions");
    });
    return reply.status(204).send();
  });

  /** Turning notifications off, and what sign-out should call. */
  app.delete("/devices/push-token", async (req, reply) => {
    const { deviceId } = await requireAuth(ctx, req);
    await usersRepo.clearPushToken(ctx.db, deviceId);
    return reply.status(204).send();
  });
}
