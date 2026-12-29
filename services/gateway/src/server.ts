import { createServer, type Server } from "node:http";
import { WebSocketServer, type WebSocket } from "ws";
import { createDb } from "@sakina/db";
import {
  changesRepo,
  chatsRepo,
  clientPayload,
  createTokenSigner,
  DomainError,
  enqueuePush,
  markOffline,
  markOnline,
  messagesRepo,
  photosRepo,
  PRESENCE_TTL_SECONDS,
  sessionsRepo,
  usersRepo,
} from "@sakina/core";
import {
  decodeClientFrame,
  OLDEST_PROTOCOL_VERSION,
  PROTOCOL_VERSION,
  Uuid,
  type ClientFrame,
  type ErrorCode,
  type ServerFrame,
} from "@sakina/protocol";
import { createBus } from "./bus.js";
import { createDoor } from "./admission.js";
import { ConnectionRegistry, sendFrame, type Connection } from "./registry.js";
import type { Env } from "./env.js";

/** A socket that has not said `hello` in this long is closed. */
const HELLO_TIMEOUT_MS = 10_000;
const HEARTBEAT_INTERVAL_MS = 30_000;
/** Per chat, per sync frame. Beyond this the client is told to backfill over HTTP. */
const SYNC_PAGE_SIZE = 200;
/** Per account, per send window: read cursors and typing notices together. */
const SIGNAL_RATE_LIMIT = 300;
/** Per account, per send window. A client sends one `sync` per connect. */
const SYNC_RATE_LIMIT = 10;
/** Per phone, per send window. A phone says `hello` once per connection. */
const HELLO_RATE_LIMIT = 60;
/** A sync pauses while this much is still waiting to leave the socket. */
const SYNC_BUFFER_LIMIT = 4 * 1024 * 1024;
const SYNC_DRAIN_TIMEOUT_MS = 30_000;
/** Frames a socket may send before `hello` succeeds. A client sends one. */
const FRAMES_BEFORE_HELLO = 5;
/** Devices one account may have connected at once. The oldest gives way. */
const SOCKETS_PER_ACCOUNT = 20;
/** Frames being worked on per socket before it stops being read from. */
const FRAMES_IN_FLIGHT = 32;
/**
 * Frames of any sort a socket is read for in one send window before it rests
 * until the window ends. Never under four times the send allowance.
 */
const MIN_FRAMES_PER_WINDOW = 1000;
/** The largest honest frame, a `sync` of 500 cursors, is about 36 KB. */
const MAX_FRAME_BYTES = 64 * 1024;
/** Sockets looked up in one query when sessions are checked again. */
const SESSION_CHECK_BATCH = 5000;
/** Pieces one message may arrive in. */
const MAX_FRAGMENTS = 128;
/** Typing by one account in one chat is passed on once in this long. */
const TYPING_REPEAT_MS = 2_000;

export async function startGateway(env: Env) {
  const { db, sql } = createDb(env.DATABASE_URL);
  const signer = createTokenSigner(env.JWT_SECRET);
  const registry = new ConnectionRegistry();
  const budget = createBudget(env.SEND_RATE_WINDOW_MS);
  const framesPerWindow = Math.max(MIN_FRAMES_PER_WINDOW, 4 * env.SEND_RATE_LIMIT);
  /** Counts session notices, so a `hello` can tell that one arrived meanwhile. */
  let sessionNotices = 0;

  const bus = createBus(
    env.REDIS_URL,
    (envelope) => {
      // Membership changes are announced on this channel, so the cached member
      // list is dropped with them: someone removed stops receiving at once.
      const { frame } = envelope;
      if (frame.t === "chat_removed") chatsRepo.invalidateMemberCache(frame.d.chat_id);
      else if (frame.t === "chat") chatsRepo.invalidateMemberCache(frame.d.id);
      registry.deliver(envelope.user_ids, envelope.frame, envelope.exclude_device_id);
    },
    (userIds) => {
      sessionNotices += 1;
      const open = [...new Set(userIds)].flatMap((id) => registry.get(id));
      void closeEndedSessions(open).catch((err) =>
        console.error("gateway session check failed:", err),
      );
    },
  );

  const httpServer: Server = createServer((req, res) => {
    if (req.url === "/health") {
      res.writeHead(200, { "content-type": "application/json" });
      res.end(JSON.stringify({ ok: true, service: "gateway", connections: registry.size }));
      return;
    }
    res.writeHead(404).end();
  });

  const wss = new WebSocketServer({
    server: httpServer,
    path: "/ws",
    maxPayload: MAX_FRAME_BYTES,
    // The type definitions do not list this one yet.
    ...({ maxFragments: MAX_FRAGMENTS } as object),
  });

  const enter = createDoor(env.TRUST_PROXY, env.MAX_PENDING_PER_CLIENT);

  wss.on("connection", (socket: WebSocket, request) => {
    const leaveDoor = enter(request);
    if (!leaveDoor) {
      socket.on("error", () => {});
      socket.terminate();
      return;
    }

    let conn: Connection | null = null;
    let framesBeforeHello = 0;
    let inFlight = 0;
    // A socket belongs to one account: one `hello` is handled at a time.
    let greeting = false;
    let framesRead = 0;
    let windowStartedAt = Date.now();
    let resting: NodeJS.Timeout | null = null;

    // Reading stops for two reasons, too much in hand and too much this window,
    // and starts again only here, when neither holds. Nothing is dropped: what
    // is not read waits in the sender's TCP window.
    const readOn = () => {
      if (socket.isPaused && !resting && inFlight < FRAMES_IN_FLIGHT) socket.resume();
    };

    const countFrame = () => {
      const now = Date.now();
      if (!resting && now - windowStartedAt >= env.SEND_RATE_WINDOW_MS) {
        windowStartedAt = now;
        framesRead = 0;
      }
      if (++framesRead < framesPerWindow || resting) return;
      socket.pause();
      resting = setTimeout(
        () => {
          resting = null;
          framesRead = 0;
          windowStartedAt = Date.now();
          readOn();
        },
        windowStartedAt + env.SEND_RATE_WINDOW_MS - now,
      );
    };

    const helloTimer = setTimeout(() => {
      if (!conn) {
        fail(socket, "unauthorized", "no hello frame");
        socket.close();
      }
    }, HELLO_TIMEOUT_MS);

    // Control frames cost a read like any other, so they are counted too.
    socket.on("ping", countFrame);
    socket.on("pong", () => {
      countFrame();
      if (conn) conn.alive = true;
    });

    socket.on("message", (raw) => {
      countFrame();
      if (conn) {
        // A frame read is a sign of life too: a pong waits behind it in line.
        conn.alive = true;
        if (conn.ended) return;
      }
      if (!conn && ++framesBeforeHello > FRAMES_BEFORE_HELLO) return socket.terminate();
      if (++inFlight >= FRAMES_IN_FLIGHT) socket.pause();
      void (async () => {
        const text = raw.toString();
        const frame = decodeClientFrame(text);
        if (!frame) return fail(socket, "bad_frame", "unparseable frame", rawRefOf(text));

        try {
          if (!conn) {
            if (frame.t !== "hello" || greeting) {
              return fail(socket, "unauthorized", "expected hello");
            }
            greeting = true;
            try {
              conn = await handleHello(frame, socket);
            } finally {
              greeting = false;
            }
            if (conn) {
              clearTimeout(helloTimer);
              leaveDoor();
              // It may have closed while `hello` was being answered, when there
              // was nothing yet for the close handler to remove.
              if (socket.readyState !== socket.OPEN) teardown();
            }
            return;
          }

          await handleFrame(conn, frame);
        } catch (err) {
          if (err instanceof DomainError) {
            return fail(socket, toErrorCode(err.code), err.message, refOf(frame));
          }
          console.error("gateway frame error:", err);
          fail(socket, "internal", "internal error", refOf(frame));
        }
      })().finally(() => {
        inFlight -= 1;
        readOn();
      });
    });

    const teardown = () => {
      clearTimeout(helloTimer);
      if (resting) clearTimeout(resting);
      leaveDoor();
      if (conn) leave(conn);
    };

    socket.on("close", teardown);
    socket.on("error", teardown);
  });

  /**
   * Takes a socket out of delivery. The phone goes offline with its newest
   * socket only: cleared eagerly so a push is not suppressed for a device that
   * just left. If the process dies instead, the TTL handles it.
   */
  function leave(conn: Connection): void {
    if (registry.remove(conn)) void markOffline(bus.redis, conn.deviceId).catch(() => {});
  }

  async function handleHello(
    frame: Extract<ClientFrame, { t: "hello" }>,
    socket: WebSocket,
  ): Promise<Connection | null> {
    if (frame.d.v < OLDEST_PROTOCOL_VERSION) {
      fail(socket, "update_required", "this version of Sakina is too old; update it");
      socket.close();
      return null;
    }
    if (frame.d.v > PROTOCOL_VERSION) {
      fail(socket, "bad_frame", `unsupported protocol version ${frame.d.v}`);
      socket.close();
      return null;
    }

    const claims = await signer.verifyAccessToken(frame.d.token);
    if (!claims) {
      fail(socket, "unauthorized", "invalid token");
      socket.close();
      return null;
    }

    // The token is bound to a device; a token replayed from a different install
    // is refused rather than silently accepted.
    if (claims.did !== frame.d.device_id) {
      fail(socket, "unauthorized", "token does not match device");
      socket.close();
      return null;
    }

    if (!budget.take(`hello:${claims.sub}/${claims.did}`, HELLO_RATE_LIMIT)) {
      fail(socket, "rate_limited", "too many connections; slow down");
      socket.close();
      return null;
    }

    const noticesBefore = sessionNotices;

    // Signed out, removed or banned since the token was issued.
    if (!(await sessionsRepo.isSessionLive(db, claims.sub, claims.did))) {
      fail(socket, "unauthorized", "invalid token");
      socket.close();
      return null;
    }

    const user = await usersRepo.findById(db, claims.sub);
    if (!user) {
      fail(socket, "unauthorized", "unknown user");
      socket.close();
      return null;
    }

    const connection: Connection = {
      socket,
      userId: claims.sub,
      deviceId: claims.did,
      alive: true,
    };

    if (socket.readyState !== socket.OPEN) return null;
    const replaced = registry.add(connection);
    if (replaced && replaced.socket !== socket) replaced.socket.close();
    const mine = registry.get(claims.sub);
    for (const extra of mine.slice(0, Math.max(0, mine.length - SOCKETS_PER_ACCOUNT))) {
      leave(extra);
      extra.socket.close();
    }

    // Visible to every gateway node, so the push worker can tell whether this
    // device needs a notification or already has the message on screen. Sent in
    // the same turn as the registration, so it cannot overtake a later goodbye.
    await markOnline(bus.redis, claims.did, PRESENCE_TTL_SECONDS);

    // A notice that arrived while the session was being looked up found no
    // socket to check.
    if (sessionNotices !== noticesBefore) await closeEndedSessions([connection]);

    await usersRepo.touchDevice(db, claims.did, frame.d.locale);

    const chats = await chatsRepo.listChatsForUser(db, claims.sub);

    sendFrame(socket, {
      t: "ready",
      d: {
        user: usersRepo.toPublicUser(user, true),
        server_time: Date.now(),
        chats,
      },
    });

    return connection;
  }

  async function handleFrame(conn: Connection, frame: ClientFrame): Promise<void> {
    switch (frame.t) {
      case "hello":
        return; // already authenticated; ignore duplicates
      case "ping":
        return sendFrame(conn.socket, { t: "pong", d: {} });
      case "send":
        return handleSend(conn, frame);
      case "read":
        return handleRead(conn, frame);
      case "typing":
        return handleTyping(conn, frame);
      case "sync":
        return handleSync(conn, frame);
    }
  }

  async function handleSend(
    conn: Connection,
    frame: Extract<ClientFrame, { t: "send" }>,
  ): Promise<void> {
    if (!budget.take(`send:${conn.userId}`, env.SEND_RATE_LIMIT)) {
      throw new DomainError("rate_limited", "too many messages; slow down");
    }

    const { message, deduped } = await messagesRepo.insertMessage(db, {
      chatId: frame.d.chat_id,
      senderId: conn.userId,
      clientId: frame.d.client_id,
      payload: clientPayload(frame.d.chat_id, frame.d.payload),
    });

    // The ack goes back even on a dedup: the client is retrying precisely
    // because it never saw one, and it needs the seq to settle its local row.
    sendFrame(conn.socket, {
      t: "sent",
      d: {
        client_id: message.client_id,
        chat_id: message.chat_id,
        id: message.id,
        seq: message.seq,
        created_at: message.created_at,
      },
    });

    if (deduped) return;

    const memberIds = await chatsRepo.getMemberIdsCached(db, frame.d.chat_id, message.seq);
    await bus.publish({
      user_ids: memberIds,
      frame: { t: "message", d: message },
      // Everyone gets the message — including the sender's other devices. Only
      // the device that sent it is skipped, since it already got the ack.
      exclude_device_id: conn.deviceId,
    });

    if ((await chatsRepo.getChatKind(db, frame.d.chat_id)) === "direct") {
      // Not waited for: the message is out, and the photo is in their next list.
      void photosRepo
        .firstWordFrame(db, message)
        .then((news) => news && bus.publish(news))
        .catch((err: unknown) => console.error("could not show a photo", err));
    }

    // Hand off to the worker rather than calling FCM here: a push is an HTTP
    // round trip to a third party, and the user watching the spinner must not
    // wait for it.
    await enqueuePush(bus.redis, {
      chat_id: frame.d.chat_id,
      seq: message.seq,
      message_id: message.id,
      sender_id: conn.userId,
      recipient_ids: memberIds.filter((id) => id !== conn.userId),
      exclude_device_id: conn.deviceId,
      is_group: memberIds.length > 2,
      queued_at: Date.now(),
    });
  }

  async function handleRead(
    conn: Connection,
    frame: Extract<ClientFrame, { t: "read" }>,
  ): Promise<void> {
    takeSignal(conn);
    if (!(await chatsRepo.isMember(db, frame.d.chat_id, conn.userId))) {
      throw new DomainError("forbidden", "not a member of this chat");
    }

    const cursor = await chatsRepo.setReadCursor(
      db,
      frame.d.chat_id,
      conn.userId,
      frame.d.up_to_seq,
    );
    const { upToSeq } = cursor;

    // The same news is passed on once; a cursor that moved is new.
    const news = `read:${conn.userId}:${frame.d.chat_id.toLowerCase()}:${upToSeq}`;
    if (!budget.take(news, 1)) return;

    await bus.publish({
      user_ids: await chatsRepo.readAudience(db, frame.d.chat_id, conn.userId, cursor),
      frame: {
        t: "read",
        d: { chat_id: frame.d.chat_id, user_id: conn.userId, up_to_seq: upToSeq },
      },
      exclude_device_id: conn.deviceId,
    });
  }

  async function handleTyping(
    conn: Connection,
    frame: Extract<ClientFrame, { t: "typing" }>,
  ): Promise<void> {
    takeSignal(conn);
    const memberIds = await chatsRepo.getMemberIdsCached(db, frame.d.chat_id);
    if (!memberIds.includes(conn.userId)) {
      throw new DomainError("forbidden", "not a member of this chat");
    }

    // Only someone who may post can be seen typing.
    if ((await chatsRepo.getChatKind(db, frame.d.chat_id)) === "channel") {
      const membership = await chatsRepo.getMembership(db, frame.d.chat_id, conn.userId);
      if (!membership || !chatsRepo.canPost(membership.kind, membership.role)) return;
    }

    const news = `typing:${conn.userId}:${frame.d.chat_id.toLowerCase()}`;
    if (!budget.take(news, 1, TYPING_REPEAT_MS)) return;

    // Typing is ephemeral and never stored — it does not consume a seq.
    await bus.publish({
      user_ids: await chatsRepo.typingRecipients(db, frame.d.chat_id, conn.userId),
      frame: { t: "typing", d: { chat_id: frame.d.chat_id, user_id: conn.userId } },
    });
  }

  /**
   * The reconnect path. The client says where it got to in each chat and gets
   * the diff — this is the whole point of a per-chat seq. A client that has been
   * offline for a week is told `has_more` and backfills over HTTP instead of
   * dragging a week of history through the socket.
   */
  async function handleSync(
    conn: Connection,
    frame: Extract<ClientFrame, { t: "sync" }>,
  ): Promise<void> {
    if (!budget.take(`sync:${conn.userId}`, SYNC_RATE_LIMIT)) {
      throw new DomainError("rate_limited", "too many sync requests; slow down");
    }

    // One page per chat, however many times a frame names it.
    const cursors = new Map(frame.d.cursors.map((c) => [c.chat_id.toLowerCase(), c]));

    for (const cursor of cursors.values()) {
      if (!(await drained(conn.socket))) return;
      // Read before the messages: what changes after it is asked for again.
      const state = await changesRepo.changeState(db, cursor.chat_id, conn.userId);
      if (!state) {
        // A phone that was away when the team took a room down is told now.
        if (await chatsRepo.wasTakenDown(db, cursor.chat_id, conn.userId)) {
          sendFrame(conn.socket, { t: "chat_removed", d: { chat_id: cursor.chat_id } });
        }
        continue;
      }

      const { messages, hasMore } = await messagesRepo.getHistory(db, {
        chatId: cursor.chat_id,
        viewerId: conn.userId,
        afterSeq: cursor.last_seq,
        limit: SYNC_PAGE_SIZE,
      });

      // Changes and deletions, for a phone that keeps count of them.
      const changes =
        cursor.change_seq === undefined && cursor.hide_seq === undefined
          ? {}
          : await changesRepo.getChanges(db, {
              chatId: cursor.chat_id,
              userId: conn.userId,
              state,
              afterChange: cursor.change_seq ?? state.changeSeq,
              afterHide: cursor.hide_seq ?? state.hideSeq,
              upToSeq: cursor.last_seq,
            });

      sendFrame(conn.socket, {
        t: "sync",
        d: { chat_id: cursor.chat_id, messages, has_more: hasMore, ...changes },
      });
    }
  }

  function takeSignal(conn: Connection): void {
    if (!budget.take(`signal:${conn.userId}`, SIGNAL_RATE_LIMIT)) {
      throw new DomainError("rate_limited", "too many requests; slow down");
    }
  }

  const heartbeat = setInterval(() => {
    for (const conn of registry.all()) {
      if (!conn.alive) {
        leave(conn);
        conn.socket.terminate();
        continue;
      }
      conn.alive = false;
      conn.socket.ping();
      // Presence keys carry a TTL so a hard crash self-heals; the heartbeat is
      // what keeps a live connection from expiring out of the set.
      void markOnline(bus.redis, conn.deviceId, PRESENCE_TTL_SECONDS).catch(() => {});
    }
    void closeEndedSessions(registry.all()).catch((err) =>
      console.error("gateway session sweep failed:", err),
    );
  }, HEARTBEAT_INTERVAL_MS);

  /**
   * A socket lives only as long as the session behind it. Checked when a change
   * is announced and on every heartbeat, so signing out, removing a device and
   * a ban reach open sockets. The database decides, not the announcement.
   */
  async function closeEndedSessions(open: Connection[]): Promise<void> {
    for (let from = 0; from < open.length; from += SESSION_CHECK_BATCH) {
      const batch = open.slice(from, from + SESSION_CHECK_BATCH);
      const live = new Set(await sessionsRepo.liveHolders(db, batch));
      for (const conn of batch) {
        if (live.has(conn)) continue;
        conn.ended = true;
        leave(conn);
        fail(conn.socket, "unauthorized", "session ended");
        conn.socket.close();
      }
    }
  }

  await new Promise<void>((resolve) => {
    httpServer.listen(env.GATEWAY_PORT, env.GATEWAY_HOST, resolve);
  });

  console.log(`gateway listening on ws://${env.GATEWAY_HOST}:${env.GATEWAY_PORT}/ws`);

  return {
    registry,
    async close() {
      clearInterval(heartbeat);
      for (const conn of registry.all()) conn.socket.close();
      wss.close();
      await new Promise<void>((resolve) => httpServer.close(() => resolve()));
      await bus.close();
      await sql.end();
    },
  };
}

/**
 * Fixed-window counters, kept per account rather than per socket so that the
 * allowance is the same however many sockets ask.
 */
function createBudget(windowMs: number) {
  const windows = new Map<string, { endsAt: number; used: number }>();
  let sweptAt = Date.now();

  return {
    take(key: string, limit: number, spanMs = windowMs): boolean {
      const now = Date.now();
      if (now - sweptAt > windowMs) {
        for (const [k, w] of windows) if (now >= w.endsAt) windows.delete(k);
        sweptAt = now;
      }
      let window = windows.get(key);
      if (!window || now >= window.endsAt) {
        window = { endsAt: now + spanMs, used: 0 };
        windows.set(key, window);
      }
      window.used += 1;
      return window.used <= limit;
    },
  };
}

/** Waits for a slow reader to catch up. False when the socket is no longer worth writing to. */
async function drained(socket: WebSocket): Promise<boolean> {
  const deadline = Date.now() + SYNC_DRAIN_TIMEOUT_MS;
  while (socket.readyState === socket.OPEN && socket.bufferedAmount > SYNC_BUFFER_LIMIT) {
    if (Date.now() > deadline) {
      socket.terminate();
      return false;
    }
    await new Promise((resolve) => setTimeout(resolve, 50));
  }
  return socket.readyState === socket.OPEN;
}

function refOf(frame: ClientFrame): string | undefined {
  return frame.t === "send" ? frame.d.client_id : undefined;
}

/**
 * The number of the message a frame that could not be read was carrying, so the
 * phone can mark that message as failed.
 */
function rawRefOf(text: string): string | undefined {
  try {
    const frame = JSON.parse(text) as { d?: { client_id?: unknown } } | null;
    const ref = Uuid.safeParse(frame?.d?.client_id);
    return ref.success ? ref.data : undefined;
  } catch {
    return undefined;
  }
}

function toErrorCode(code: DomainError["code"]): ErrorCode {
  switch (code) {
    case "unauthorized":
      return "unauthorized";
    case "forbidden":
    case "code_required":
    case "too_late":
      return "forbidden";
    case "not_found":
      return "not_found";
    case "rate_limited":
      return "rate_limited";
    case "bad_request":
    case "conflict":
      return "bad_frame";
    case "internal":
      return "internal";
  }
}

function fail(socket: WebSocket, code: ErrorCode, message: string, ref?: string): void {
  const frame: ServerFrame = { t: "error", d: { code, message, ...(ref ? { ref } : {}) } };
  sendFrame(socket, frame);
}
