import type { WebSocket } from "ws";
import { encodeFrame, type ServerFrame } from "@sakina/protocol";

export interface Connection {
  socket: WebSocket;
  userId: string;
  deviceId: string;
  /** Heartbeat flag — cleared on each ping sweep, set again by the pong handler. */
  alive: boolean;
  /** Its session is over: nothing more it sends is acted on. */
  ended?: boolean;
}

/**
 * Connections held by this process, keyed user -> device -> connection.
 *
 * Keyed by device rather than by user because one account is expected on
 * several installs at once, and delivery has to address them individually: the
 * device that sent a message gets an ack, its siblings get the message itself.
 */
export class ConnectionRegistry {
  private readonly byUser = new Map<string, Map<string, Connection>>();
  /** The newest socket of each phone, whichever account it is signed in to. */
  private readonly newest = new Map<string, Connection>();

  add(conn: Connection): Connection | undefined {
    const devices = this.byUser.get(conn.userId) ?? new Map<string, Connection>();
    // A reconnect from the same device replaces the old socket; the caller
    // closes the stale one so we do not leak half-dead connections.
    const previous = devices.get(conn.deviceId);
    devices.set(conn.deviceId, conn);
    this.byUser.set(conn.userId, devices);
    this.newest.set(conn.deviceId, conn);
    return previous;
  }

  /**
   * True when this was the newest socket of its phone, which is when the phone
   * stops being online. An older socket closing late says nothing about it.
   */
  remove(conn: Connection): boolean {
    const devices = this.byUser.get(conn.userId);
    // Only remove if it is still the current connection for that device —
    // a slow close from a replaced socket must not evict its replacement.
    if (devices?.get(conn.deviceId) === conn) devices.delete(conn.deviceId);
    if (devices?.size === 0) this.byUser.delete(conn.userId);

    if (this.newest.get(conn.deviceId) !== conn) return false;
    this.newest.delete(conn.deviceId);
    return true;
  }

  get(userId: string): Connection[] {
    const devices = this.byUser.get(userId);
    return devices ? [...devices.values()] : [];
  }

  all(): Connection[] {
    return [...this.byUser.values()].flatMap((devices) => [...devices.values()]);
  }

  get size(): number {
    return this.all().length;
  }

  deliver(userIds: string[], frame: ServerFrame, excludeDeviceId?: string): number {
    const encoded = encodeFrame(frame);
    let delivered = 0;

    for (const userId of userIds) {
      for (const conn of this.get(userId)) {
        if (excludeDeviceId && conn.deviceId === excludeDeviceId) continue;
        if (write(conn.socket, encoded)) delivered += 1;
      }
    }

    return delivered;
  }
}

export function sendFrame(socket: WebSocket, frame: ServerFrame): void {
  write(socket, encodeFrame(frame));
}

/**
 * Bytes a socket may have waiting before it is dropped. A reader that far behind
 * costs memory for as long as it stays, and loses nothing by going: it asks for
 * the difference with `sync` when it reconnects.
 */
export const MAX_UNSENT_BYTES = 16 * 1024 * 1024;

function write(socket: WebSocket, encoded: string): boolean {
  if (socket.readyState !== socket.OPEN) return false;
  if (socket.bufferedAmount > MAX_UNSENT_BYTES) {
    socket.terminate();
    return false;
  }
  socket.send(encoded);
  return true;
}
