import type { FastifyInstance } from "fastify";
import {
  DomainError,
  PHOTO_BYTES,
  photoFile,
  photosRepo,
  takeUploadBudget,
  type UploadTicket,
} from "@sakina/core";
import { PhotoUploadBody, PhotoUrlQuery } from "@sakina/protocol";
import { requireAuth, type AppContext } from "../app.js";

/** How long the address of a photo works. */
const PHOTO_URL_SECONDS = 3600;

/**
 * Uploading a photo and reading one. Putting it up is with the thing it shows:
 * `/me/photo` and `/chats/:id/photo`.
 */
export function registerPhotoRoutes(app: FastifyInstance, ctx: AppContext): void {
  app.post("/photos", async (req, reply) => {
    const { userId } = await requireAuth(ctx, req);
    const body = PhotoUploadBody.parse(req.body);
    const sizes = { large: body.size, small: body.small_size };
    for (const size of ["large", "small"] as const) {
      if (sizes[size] > PHOTO_BYTES[size]) {
        throw new DomainError(
          "bad_request",
          `the ${size} photo may not exceed ${PHOTO_BYTES[size] / 1024}KB`,
        );
      }
    }

    await takeUploadBudget(ctx.redis, userId, body.size + body.small_size);
    const key = await photosRepo.createPhoto(ctx.db, userId);
    const [large, small] = await Promise.all(
      (["large", "small"] as const).map((size) =>
        ctx.storage.createUpload({
          key: photoFile(key, size),
          mime: "image/jpeg",
          size: sizes[size],
        }),
      ),
    );
    const put = ({ url, method, headers }: UploadTicket) => ({ url, method, headers });
    return reply
      .status(201)
      .send({ key, large: put(large!), small: put(small!), expires_in: large!.expiresIn });
  });

  /**
   * An address for one size of a photo. Whether the caller may see it is asked
   * every time, and every other case is answered the same.
   */
  app.get("/photos/url", async (req, reply) => {
    const { userId } = await requireAuth(ctx, req);
    const { key, size } = PhotoUrlQuery.parse(req.query);
    if (!(await photosRepo.mayOpenPhoto(ctx.db, userId, key))) {
      throw new DomainError("not_found", "photo not found");
    }
    const url = await ctx.storage.createDownloadUrl(photoFile(key, size), PHOTO_URL_SECONDS);
    return reply.send({ key, size, url, expires_in: PHOTO_URL_SECONDS });
  });
}
