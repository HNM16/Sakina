import type { FastifyInstance } from "fastify";
import {
  cleanAbout,
  cleanName,
  changesRepo,
  DomainError,
  peopleRepo,
  photosRepo,
  publishFanout,
  takeLimit,
  usersRepo,
} from "@sakina/core";
import {
  ABOUT_MAX_LENGTH,
  NAME_MAX_LENGTH,
  SetPhotoBody,
  UpdateMeBody,
  type MeUser,
} from "@sakina/protocol";
import { requireAuth, type AppContext } from "../app.js";

const NAME_CHANGES_PER_DAY = 20;
const NEW_LINKS_PER_DAY = 20;

/** Length as a person counts it: one for each code point. */
const lengthOf = (text: string) => [...text].length;

export function registerMeRoutes(app: FastifyInstance, ctx: AppContext): void {
  async function ownUser(userId: string) {
    const user = await usersRepo.findById(ctx.db, userId);
    if (!user) throw new DomainError("not_found", "user not found");
    const me: MeUser = { ...usersRepo.toPublicUser(user, true), about: user.about };
    return me;
  }

  /**
   * Tells the person's own devices that they changed, and with `toContacts` the
   * people they have a direct chat with. Everybody else learns at their next
   * `ready`. The change is saved by now, so a failure here is only logged.
   */
  async function announce({ about: _, ...user }: MeUser, toContacts: boolean): Promise<void> {
    const failed = (err: unknown) => app.log.warn({ err }, "could not announce a changed profile");
    try {
      const contacts = toContacts ? await peopleRepo.directContactIds(ctx.db, user.id) : [];
      for (const envelope of await photosRepo.userFrames(ctx.db, user, [user.id, ...contacts])) {
        void publishFanout(ctx.redis, envelope).catch(failed);
      }
    } catch (err) {
      failed(err);
    }
  }

  app.get("/me", async (req, reply) => {
    const { userId, deviceId } = await requireAuth(ctx, req);

    const [user, devices, identities] = await Promise.all([
      ownUser(userId),
      usersRepo.listDevices(ctx.db, userId),
      usersRepo.listIdentities(ctx.db, userId),
    ]);

    return reply.send({
      user,
      identities: identities.map((i) => ({
        kind: i.kind,
        value: i.value,
        verified: i.verifiedAt !== null,
      })),
      devices: devices.map((d) => usersRepo.toDeviceSummary(d, deviceId.toLowerCase())),
    });
  });

  app.patch("/me", async (req, reply) => {
    const { userId } = await requireAuth(ctx, req);
    const body = UpdateMeBody.parse(req.body);

    const displayName =
      body.display_name === undefined ? undefined : cleanName(body.display_name);
    if (displayName === "") throw new DomainError("bad_request", "a name cannot be empty");
    if (displayName !== undefined && lengthOf(displayName) > NAME_MAX_LENGTH) {
      throw new DomainError("bad_request", `a name is at most ${NAME_MAX_LENGTH} characters`);
    }
    const about = typeof body.about === "string" ? cleanAbout(body.about) : body.about;
    if (about && lengthOf(about) > ABOUT_MAX_LENGTH) {
      throw new DomainError("bad_request", `about is at most ${ABOUT_MAX_LENGTH} characters`);
    }

    if (body.username !== undefined) {
      await takeLimit(
        ctx.redis,
        [{ key: `name-change:${userId}`, max: NAME_CHANGES_PER_DAY, windowSeconds: 86_400 }],
        "too many changes; try again later",
      );
    }

    await peopleRepo.updateProfile(
      ctx.db,
      userId,
      { displayName, about, username: body.username },
      ctx.blockedWords,
    );
    const user = await ownUser(userId);
    // About is not in the frame, so a change of it alone is news to nobody else.
    await announce(user, body.display_name !== undefined || body.username !== undefined);
    return reply.send({ user });
  });

  /** Puts the changed photo's files away and tells who should know. */
  async function photoChanged(userId: string, change: photosRepo.PhotoChange) {
    const user = await ownUser(userId);
    if (change.changed) {
      // Saved by now, so a failure here is only logged; the sweep tries again.
      void changesRepo
        .removeDeletedFiles(ctx.db, ctx.storage, change.files)
        .catch((err: unknown) => app.log.warn({ err }, "could not remove an old photo"));
      await announce(user, true);
    }
    return { user };
  }

  app.put("/me/photo", async (req, reply) => {
    const { userId } = await requireAuth(ctx, req);
    const { key } = SetPhotoBody.parse(req.body);
    const change = await photosRepo.setPhoto(ctx.db, ctx.storage, userId, key, { userId });
    return reply.send(await photoChanged(userId, change));
  });

  app.delete("/me/photo", async (req, reply) => {
    const { userId } = await requireAuth(ctx, req);
    const change = await photosRepo.removePhoto(ctx.db, { userId }, userId);
    return reply.send(await photoChanged(userId, change));
  });

  app.get("/me/link", async (req, reply) => {
    const { userId } = await requireAuth(ctx, req);
    return reply.send({ token: await peopleRepo.linkToken(ctx.db, userId) });
  });

  app.post("/me/link", async (req, reply) => {
    const { userId } = await requireAuth(ctx, req);
    await takeLimit(
      ctx.redis,
      [{ key: `link-new:${userId}`, max: NEW_LINKS_PER_DAY, windowSeconds: 86_400 }],
      "too many changes; try again later",
    );
    return reply.send({ token: await peopleRepo.replaceLinkToken(ctx.db, userId) });
  });
}
