# How it works underneath: Telegram and Sakina

Checked 2026-12-26, then corrected the same day by the senior against the same
sources. Notes in our own words; no code or strings copied.

Sources, all fetched that day from the default branch:

- **[schema]** TDLib `td/generate/scheme/td_api.tl`, version 1.8.73 per its `CMakeLists.txt`
- **[tdlib]** other TDLib source files, named where used
- **[android]** Telegram for Android, `gradle.properties` says 13.4.6

The schema is TDLib's client API, not the server protocol. It shows how a client
models a feature; anything about the server is marked *inferred*. Sakina
citations are `path:line`. Sakina problems marked **bug** were found by reading
the code and have not been reproduced.

Short paths: `server.ts` = `services/gateway/src/server.ts`; `repository.dart`,
`local_store.dart`, `media_service.dart` = `apps/mobile/lib/src/…`
(`repository.dart` is `chat_repository.dart`); `chats.ts` =
`packages/core/src/repo/chats.ts` unless it says `routes/`; `schema.ts` =
`packages/db/src/schema.ts`; `frames.ts`, `http.ts` = `packages/protocol/src/…`.

## Fix first

Three faults in what already exists, ahead of any new feature.

1. **bug: someone else's read clears my unread count.** The gateway sends each
   member's `read` to the other members (`server.ts:249-256`). The client stores
   it as its own cursor without looking at `user_id` (`repository.dart:359-363`).
2. **bug: a long chat opens at its oldest messages.** `loadMessages` sorts
   ascending and takes 100 (`local_store.dart:158-166`), so it returns the first
   100, including none of the unsent ones. Online, a history fetch hides this;
   offline, nothing does.
3. **bug: sync can leave permanent holes.** The cursor is the highest `seq` held
   (`local_store.dart:216-223`). When `has_more` is set, the client fetches the
   newest 100 instead of the next page (`repository.dart:394-402`), so more than
   300 missed messages leaves a gap nothing refills. Separately, `ready` stores
   each chat's last message (`local_store.dart:88-98`); if the link drops before
   the sync reply, the next cursor starts past everything missed.

## Message identity and ordering

- **Telegram.** A message id is unique within its chat and history is returned
  in id order. Unsent messages carry a temporary id, replaced on success
  (`updateMessageSendSucceeded` gives the old one). Server ids are shifted up 20
  bits so local messages can sit between them ([schema]; [tdlib] `MessageId.h`).
- **Sakina.** Server-assigned `seq` per chat under a row lock, plus a device
  `client_id` (`packages/core/src/repo/messages.ts:64-134`,
  `packages/db/src/schema.ts:382-388`). Unsent sorts last
  (`local_store.dart:163`). *Inferred:* frames are handled concurrently
  (`server.ts:66-88`), so a flushed offline queue may get `seq` out of the order
  it was typed.
- **Gap.** The model is sound; queued messages need to be sent in order.

## Sending and retry

- **Telegram.** A message is pending or failed; a failure records the error,
  whether retry is allowed and how long to wait, and resend is an explicit call
  that keeps the order given (`messageSendingStateFailed`, `resendMessages`).
- **Sakina.** Idempotent on `(chat_id, client_id)` (`messages.ts:60-61,139-145`).
  Failed and pending are both resent on every reconnect
  (`local_store.dart:187-195`), even a permanent refusal. Offline sends are also
  held in the socket's own queue (`socket_client.dart:165-171`), so each goes
  twice, against a limit of 30 per 10 s (`services/gateway/src/env.ts:11-12`).
- **Gap.** No difference between "try again later" and "will never send", and a
  long offline queue trips the rate limit.

## Edits and deletes

- **Telegram.** `editMessageText` changes a message in place; `edit_date` and
  `updateMessageContent` / `updateMessageEdited` tell clients. Delete is for me
  or for everyone (`revoke`), announced by `updateDeleteMessages` ([schema]).
- **Sakina.** `edited_at` and `deleted_at` exist (`schema.ts:379-380`,
  `packages/protocol/src/message.ts` `Message`), but there is no frame or route
  that sets them (`packages/protocol/src/frames.ts:66-73,169-180`), and
  `after_seq` never revisits an old message (`messages.ts:181-188`).
- **Gap.** A wrong message cannot be fixed or withdrawn, and adding it needs a
  second per-chat change cursor so offline devices learn of changes.

## Read state

- **Telegram.** Two cursors per chat: what I have read
  (`updateChatReadInbox`, with the unread count) and what the other side has
  read (`updateChatReadOutbox`). Reading is reported by viewing messages
  (`viewMessages`). Groups can list viewers (`messageViewers`).
- **Sakina.** One cursor per member, monotonic (`schema.ts:352`,
  `chats.ts:398-410`). Chat summaries carry only the viewer's own
  (`message.ts` `ChatSummary.read_up_to_seq`). Client states stop at
  pending/sent/failed (`models.dart:10`), although `docs/ARCHITECTURE.md`
  describes delivered and read.
- **Gap.** No peer cursor reaches the client, so there are no read ticks, and
  bug 1 above.

## Sync after being offline

- **Telegram.** Updates carry sequence counters; on a gap the client waits
  briefly, then asks for the difference, and there is a "too long" answer that
  resets ([tdlib] `UpdatesManager.cpp`; the wait is at most 0.7 s,
  `UpdatesManager.h`). The difference carries new messages and, beside them, every
  other kind of update, deletes included (`other_updates_` in the same file). The
  UI shows waiting, connecting, updating, ready (`connectionState*`).
- **Sakina.** Per-chat `after_seq`, 200 per chat, then HTTP
  (`server.ts:281-299`), at most 500 cursors (`frames.ts:55-61`). The client does
  no gap check on live messages (`repository.dart:429-451`).
- **Gap.** Only new messages sync, and catch-up has the holes in bug 3.

## Drafts

- **Telegram.** One draft per chat or topic, with reply target and date: text, or
  an unsent voice or video note, pushed to the client by `updateChatDraftMessage`
  and shown in the chat list ([schema]). Drafts are kept on the server; Android has
  a setting that deletes all of them ([android] `strings.xml`,
  `PrivacyDeleteCloudDrafts`).
- **Sakina.** None; no table, frame or local column
  (`local_store.dart:42-68`).
- **Gap.** Half-written text is lost when the app is closed; a local-only draft
  column would cover most of it.

## Reactions

- **Telegram.** Per message, per reaction: a count, whether I chose it, and up to
  three recent senders; each chat sets which are allowed; unread reactions are
  tracked (`messageReaction`, `ChatAvailableReactions`).
- **Sakina.** None.
- **Gap.** Acknowledging something takes a whole message, which costs data and
  buzzes a phone.

## Media: previews, partial download, auto-download

- **Telegram.** A photo or video carries a tiny JPEG inside the message itself,
  usually no more than 40 px (`minithumbnail`), plus separate thumbnail sizes. A
  file knows how much is already on disk; download takes an offset, a limit and a
  priority, so it resumes and can stream (`localFile`, `downloadFile`).
  Auto-download is set per network type (Wi-Fi, mobile, roaming) with size caps
  for photo, video and other (`autoDownloadSettings`, `NetworkType`). Android's
  shipped presets ([android] `DownloadController.java`):

  | Default for | Photo | Video | File |
  | --- | --- | --- | --- |
  | Roaming (low) | on | off | off |
  | Mobile (medium) | on | 10 MB | 1 MB |
  | Wi-Fi (high) | on | 15 MB | 3 MB |

  A photo limit of 1 MB is stored, but the check lets photos through at any size.
  Voice notes up to 512 KB download in every preset, unless auto-download is off. On mobile and Wi-Fi a
  video over its limit still has its beginning fetched.

- **Sakina.** Presigned direct upload (`routes/media.ts:37-72`); `thumb_key` is
  defined (`message.ts` `MediaPayload`) but nothing makes thumbnails
  (`docs/MEDIA.md`, "What is not built"). Nothing fetches until tapped unless
  cached (`media_bubble.dart:62-63` under `ui/sections/chats/`). Upload and
  download hold the whole file in memory and restart from zero
  (`media_service.dart:136-145,188-198`).
- **Gap.** A photo is a blank tile or a full download, and a dropped link throws
  away everything already paid for.

## Voice notes

- **Telegram.** Duration, a 5-bit waveform, MIME type (usually Opus in OGG), and
  optional transcription (`voiceNote`). It can start uploading while still being
  recorded (`preliminaryUploadFile`), and the next one can be preloaded.
- **Sakina.** `VoicePayload` with duration and up to 128 values of 0-31 is
  defined (`message.ts` `VoicePayload`); nothing records or plays
  (`docs/MEDIA.md`).
- **Gap.** The wire format is ready and the feature does not exist.

## Storage

- **Telegram.** Usage reported by chat and type; cleanup by total size, age since
  last access, count, file type and chat, sparing thumbnails and profile photos
  by default (`getStorageStatistics`, `optimizeStorage`). Data use is counted by
  network (`networkStatistics`).
- **Sakina.** Downloads are cached for good in the OS cache directory
  (`media_service.dart:166-174`); no usage screen or limit. Server orphans are
  never swept (`docs/MEDIA.md`).
- **Gap.** The user cannot see or free what the app is taking on a small phone.

## Usernames and public links

- **Telegram.** Users, supergroups and channels can hold usernames, one editable
  and possibly several more; a name resolves to one chat (`usernames`,
  `searchPublicChat`). Messages have shareable links (`getMessageLink`).
- **Sakina.** Unique separately for users and chats (`schema.ts:81,338`), and the
  schema comment admits they must become one space (`schema.ts:321-326`). Only
  channels can set one (`routes/chats.ts:187-189`); `/me` is read-only
  (`services/api/src/routes/me.ts:6`).
- **Gap.** A person cannot take a name or be found by it.

## Invite links

- **Telegram.** Many named links per chat, each with expiry, member limit or
  approval of join requests, revocable, with a join count; the target can be
  previewed before joining (`chatInviteLink`, `checkChatInviteLink`,
  `processChatJoinRequest`).
- **Sakina.** `invite_codes` are for signing up, not joining a chat
  (`schema.ts:268-280`). Joining exists only for public channels by handle
  (`routes/chats.ts:161-176`).
- **Gap.** A family group or private channel cannot be shared as a link.

## Search

- **Telegram.** Separate searches for my chats, public chats, messages across
  chats (date and type filters) and within one chat (sender, media filter);
  local history can be read without the network (`searchChats`,
  `searchPublicChats`, `searchMessages`, `searchChatMessages`).
- **Sakina.** No search route (`services/api/src/routes/`) and no local query.
- **Gap.** Nothing can be found, people included; the Tajik collation noted in
  `docs/ARCHITECTURE.md` has no consumer yet.

## Folders and archive

- **Telegram.** Main, Archive and custom folders are lists; a chat has a position
  and pin in each. Folders include or exclude by rule and by chat
  (`chatFolder`, `chatPosition`). Settings decide whether a new message pulls a
  chat out of Archive (`archiveChatListSettings`).
- **Sakina.** One list ordered by latest message (`local_store.dart:123-137`).
- **Gap.** No pin or archive; those two matter long before folders do.

## Notification settings

- **Telegram.** Defaults for private chats, groups and channels, overridden per
  chat: mute duration, sound, preview, mentions, pinned
  (`chatNotificationSettings`, `scopeNotificationSettings`).
- **Sakina.** `muted_until` exists (`schema.ts:353`) but nothing reads or writes
  it; push targets ignore it (`packages/core/src/repo/users.ts:177-197`). Push
  text is hard-coded Tajik (`services/worker/src/worker.ts:65`), against the
  Russian-first rule.
- **Gap.** A busy group cannot be muted.

## Sessions and devices

- **Telegram.** A list with device, app, platform, location and last activity;
  end one or all others; idle sessions expire after 1-366 days; a new login can
  be flagged unconfirmed; QR sign-in (`session`, `terminateSession`,
  `setInactiveSessionTtl`, `confirmQrCodeAuthentication`).
- **Sakina.** 15-minute access and 90-day rotating refresh tokens bound to a
  device (`packages/core/src/tokens.ts:10-11`); `/me` lists devices; logout ends
  only the current one (`routes/auth.ts:208-214`). Rotation revokes the old token
  at once (`packages/core/src/repo/sessions.ts:53-61`), so a lost response on a
  bad link signs the person out (*inferred*).
- **Gap.** A lost phone cannot be cut off from another, and rotation needs a
  short grace window.

## Groups and channels: limits

- **Telegram.** A basic group holds 200 and is upgraded to a supergroup beyond
  that; supergroups and channels are described as unlimited in the schema (the
  live cap is a server setting the schema does not state). Granular admin rights,
  member restrictions, slow mode, forwarded history setting.
- **Sakina.** 200 per request, no total cap (`http.ts:158-161`,
  `chats.ts:279-307`). Owner, admin, member only (`schema.ts:305`). Member
  previews and live `chat` updates stop at 64 (`chats.ts:37`,
  `routes/chats.ts:41`), though the comment above expects groups of 200 to fit.
- **Gap.** Past 64 members some people get no live change to the group, and may
  see unnamed senders (*inferred*).

## Calls signalling

- **Telegram.** The server relays call state and opaque signalling bytes; clients
  declare protocol layers and libraries, and get relay servers for the call
  (`createCall`, `sendCallSignalingData`, `callProtocol`, `callServer`).
  Auto-download settings include less data for calls.
- **Sakina.** Designed, not built: four frames over the same socket and TURN
  (`docs/CALLS.md`); none are in `frames.ts:66-73`.
- **Gap.** No calls; when built, carry a protocol version from the first one.

## Proxies and bad networks

- **Telegram.** Built-in SOCKS5, HTTP and MTProto proxies, and since August 2026 a
  fourth kind that runs over a web address (`proxyTypeWeb`; desktop 7.1, which
  warns about its risks from 7.1.2). All testable before use,
  and the app is told when the network changes so it reconnects at once
  (`proxy`, `pingProxy`, `setNetworkType`).
- **Sakina.** A direct WebSocket with backoff up to 30 s
  (`socket_client.dart:88,144-156`); no proxy and no network-change signal.
- **Gap.** After switching from Wi-Fi to mobile the app can wait out a timer, and
  if the server is throttled there is no other route.
