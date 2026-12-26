import { createServer, type Server } from "node:http";
import { Redis } from "ioredis";
import { createDb } from "@sakina/db";
import {
  ApnsPushProvider,
  changesRepo,
  chatsRepo,
  ConsolePushProvider,
  dequeuePush,
  FcmPushProvider,
  messagesRepo,
  onlineDevices,
  pushCopy,
  queueDepth,
  reportsRepo,
  signInCopy,
  storageFrom,
  usersRepo,
  type PushJob,
  type PushMessage,
  type PushProvider,
  type SignInJob,
} from "@sakina/core";
import type { Env } from "./env.js";

/**
 * Turns "a message was stored" into "a phone buzzes".
 *
 * Sits behind a Redis queue rather than in the gateway's send path, because
 * calling FCM or APNs is an HTTP round trip to a third party that can be slow
 * or down, and the person watching the send spinner must not wait for it.
 */

export interface WorkerStats {
  processed: number;
  sent: number;
  skippedOnline: number;
  retired: number;
  failed: number;
  /** Old reports deleted, when REPORT_PURGE is on. */
  reportsDeleted: number;
}

const DAY_MS = 24 * 60 * 60 * 1000;

export async function startWorker(env: Env) {
  const { db, sql } = createDb(env.DATABASE_URL);
  const redis = new Redis(env.REDIS_URL, { maxRetriesPerRequest: null });

  const consoleProvider = new ConsolePushProvider();
  const providers = buildProviders(env, consoleProvider);

  const stats: WorkerStats = {
    processed: 0,
    sent: 0,
    skippedOnline: 0,
    retired: 0,
    failed: 0,
    reportsDeleted: 0,
  };

  let running = true;

  async function handle(job: PushJob): Promise<void> {
    stats.processed += 1;

    // Asked now rather than when the job was queued, so a chat muted meanwhile
    // stays quiet, and a message deleted meanwhile is not announced.
    if (await messagesRepo.isDeleted(db, job.message_id)) return;
    const muted = await chatsRepo.mutedMemberIds(db, job.chat_id, job.recipient_ids);
    const hidden = await changesRepo.hiddenBy(db, job.chat_id, job.seq);
    const targets = await usersRepo.pushTargetsForUsers(
      db,
      job.recipient_ids.filter((id) => !muted.has(id) && !hidden.has(id)),
    );
    if (targets.length === 0) return;

    // The whole point of presence: a device with the app open already has the
    // message on screen. Notifying it would be noise.
    const live = await onlineDevices(
      redis,
      targets.map((t) => t.deviceId),
    );

    for (const target of targets) {
      if (target.deviceId === job.exclude_device_id) continue;
      if (live.has(target.deviceId)) {
        stats.skippedOnline += 1;
        continue;
      }
      if (!target.pushToken || target.pushProvider === "none") continue;

      // In the language of the phone it goes to; Russian when it named none.
      const copy = pushCopy(target.locale ?? undefined, job.is_group);
      const message: PushMessage = {
        token: target.pushToken,
        title: copy.title,
        body: copy.body,
        // No message text, ever. The client wakes, syncs by seq, and renders
        // the real content locally. See packages/core/src/push.ts.
        data: {
          chat_id: job.chat_id,
          seq: String(job.seq),
          message_id: job.message_id,
          sender_id: job.sender_id,
        },
        // Ten unread messages in one chat should be one notification, not ten.
        collapseKey: job.chat_id,
      };

      await deliver(target.pushProvider, target.deviceId, message);
    }
  }

  /** A new sign-in, to every other phone of the account that is not connected. */
  async function tellOfSignIn(job: SignInJob): Promise<void> {
    stats.processed += 1;
    const targets = await usersRepo.pushTargetsForUsers(db, [job.user_id]);
    const others = targets.filter((t) => t.deviceId !== job.device_id);
    if (others.length === 0) return;
    // A connected phone already has the frame.
    const live = await onlineDevices(
      redis,
      others.map((t) => t.deviceId),
    );
    for (const target of others) {
      if (live.has(target.deviceId)) {
        stats.skippedOnline += 1;
        continue;
      }
      if (!target.pushToken || target.pushProvider === "none") continue;
      await deliver(target.pushProvider, target.deviceId, {
        token: target.pushToken,
        ...signInCopy(target.locale ?? undefined),
        data: { type: "new_sign_in", device_id: job.handle },
        collapseKey: "new-sign-in",
      });
    }
  }

  async function deliver(
    via: "fcm" | "apns",
    deviceId: string,
    message: PushMessage,
  ): Promise<void> {
    const provider = providers[via];
    if (!provider) return;

    // One device's failure is one device's: the rest of the job still goes.
    const outcome = await provider
      .send(message)
      .catch((err) => ({ status: "failed" as const, reason: String(err) }));

    switch (outcome.status) {
      case "sent":
        stats.sent += 1;
        await usersRepo.recordPushSuccess(db, deviceId);
        break;
      case "unregistered":
        // Authoritative — the app is gone from that device. Retire the token
        // rather than retrying it forever.
        stats.retired += 1;
        await usersRepo.recordPushFailure(db, deviceId, true);
        break;
      case "failed":
        stats.failed += 1;
        await usersRepo.recordPushFailure(db, deviceId, false);
        break;
    }
  }

  async function loop(): Promise<void> {
    while (running) {
      try {
        const job = await dequeuePush(redis, 5);
        if (job) await ("chat_id" in job ? handle(job) : tellOfSignIn(job));
      } catch (err) {
        // A bad job must not take the worker down with it.
        console.error("push job failed:", err);
        await new Promise((r) => setTimeout(r, 500));
      }
    }
  }

  const httpServer: Server = createServer(async (req, res) => {
    if (req.url === "/health") {
      res.writeHead(200, { "content-type": "application/json" });
      res.end(
        JSON.stringify({
          ok: true,
          service: "worker",
          push_provider: env.PUSH_PROVIDER,
          queue_depth: await queueDepth(redis),
          ...stats,
        }),
      );
      return;
    }

    // Lets a test assert what was actually sent, without a handset or a
    // Firebase project. Off in production by construction — loadEnv refuses.
    const local = /^(::1|(::ffff:)?127\.)/.test(req.socket.remoteAddress ?? "");
    if (req.url === "/dev/pushes" && env.PUSH_DEV_INSPECT && local) {
      res.writeHead(200, { "content-type": "application/json" });
      res.end(JSON.stringify({ pushes: consoleProvider.sent }));
      return;
    }

    res.writeHead(404).end();
  });

  // Once at the start and then daily. Without the setting nothing is deleted.
  let purging: Promise<void> = Promise.resolve();
  let daily: NodeJS.Timeout | undefined;
  if (env.REPORT_PURGE) {
    // Only removal is asked of the storage, so no address is ever signed here.
    const storage = storageFrom(env, "");
    const purge = () => {
      purging = reportsRepo
        .purgeClosedReports(db, storage, env.REPORT_KEEP_DAYS)
        .then((gone) => {
          stats.reportsDeleted += gone;
          if (gone > 0) console.log(`deleted ${gone} old report(s)`);
        })
        .catch((err) => console.error("could not delete old reports:", err));
    };
    purge();
    daily = setInterval(purge, DAY_MS);
  }

  await new Promise<void>((resolve) => {
    httpServer.listen(env.WORKER_PORT, env.WORKER_HOST, resolve);
  });

  console.log(`worker listening on :${env.WORKER_PORT} (push: ${env.PUSH_PROVIDER})`);
  void loop();

  return {
    stats,
    async close() {
      running = false;
      clearInterval(daily);
      await purging;
      await new Promise<void>((resolve) => httpServer.close(() => resolve()));
      await Promise.allSettled(Object.values(providers).map((p) => p?.close?.()));
      redis.disconnect();
      await sql.end();
    },
  };
}

function buildProviders(
  env: Env,
  consoleProvider: ConsolePushProvider,
): Partial<Record<"fcm" | "apns", PushProvider>> {
  if (env.PUSH_PROVIDER === "console") {
    return { fcm: consoleProvider, apns: consoleProvider };
  }

  const providers: Partial<Record<"fcm" | "apns", PushProvider>> = {};

  if (env.FCM_PROJECT_ID && env.FCM_CLIENT_EMAIL && env.FCM_PRIVATE_KEY) {
    providers.fcm = new FcmPushProvider({
      projectId: env.FCM_PROJECT_ID,
      clientEmail: env.FCM_CLIENT_EMAIL,
      privateKey: env.FCM_PRIVATE_KEY,
    });
  }

  if (env.APNS_TEAM_ID && env.APNS_KEY_ID && env.APNS_PRIVATE_KEY) {
    providers.apns = new ApnsPushProvider({
      teamId: env.APNS_TEAM_ID,
      keyId: env.APNS_KEY_ID,
      privateKey: env.APNS_PRIVATE_KEY,
      bundleId: env.APNS_BUNDLE_ID,
      environment: env.APNS_ENVIRONMENT,
    });
  }

  return providers;
}
