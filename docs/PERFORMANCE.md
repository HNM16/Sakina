# Performance

Two benchmarks, both runnable, both with a pass/fail bar. Numbers below are from
this repository on a dev container — the shape is what matters, not the absolute
values on your hardware.

The design prototype has a third one of its own: [120 frames a second](#120-frames-a-second).

```bash
pnpm bench             # both
pnpm bench:fps         # frame rate under message load (needs playwright)
pnpm bench:throughput  # gateway latency and saturation
```

---

## First in the brief for the rebuild: photos

**A photo in a chat is opened only as large as it is shown, counted in the real
dots of the screen. The full one opens only in the viewer, and there too with a
limit.**

Today `media_bubble.dart` sets no decode size, in the chat or in the viewer.
Photos are sent at up to 2048 px, so one of 2048 × 1536 takes about 12.6 MB of
memory (arithmetic, not measured). Do this in the first week of the rebuild, with
a check. Then measure one cheap phone, and only then set numbers (R8 in
`docs/decisions/2026-12-26-rnd-round-1.md`).

---

## Frame rate

`tools/dev-client/bench-fps.mjs` drives a real Chromium tab with a burst of
incoming messages while sampling `requestAnimationFrame` and the long-task
observer, under **4× CPU throttling** — because everything is 60fps on a laptop
and the target device is a 40-dollar Android.

Two instruments, because they answer different questions. rAF deltas show what
the user sees; long tasks show *why*. A task blocking the main thread for 90ms
is the cause, the dropped frames are the symptom.

### Before and after

120 messages, 4× CPU throttle:

| | Before | After |
| --- | --- | --- |
| p50 frame | 16.7ms | 16.7ms |
| **p95 frame** | **50.0ms** | **16.8ms** |
| **p99 frame** | **133.3ms** | **16.8ms** |
| worst frame | 150.0ms | 16.8ms |
| dropped (>25ms) | 21 (8.2%) | **0** |
| frozen (>50ms) | 10 (3.9%) | **0** |
| long tasks | 9, worst 90ms | **0** |
| main thread blocked | **566ms** | **0ms** |

At 300 messages and 6× throttle it still holds: one dropped frame in 607, no
long tasks at all.

Average FPS is deliberately not the headline. An app that renders 200 frames at
4ms and 10 at 300ms averages out fine and feels broken.

### What was wrong

One thing, in two places: **the whole view was rebuilt on every incoming
message.**

The dev client cleared its message container and recreated every bubble each
time a frame arrived — quadratic in the number of messages, and a burst of
twenty in one tick meant twenty full rebuilds, nineteen of them thrown away
before anything painted.

Three fixes:

- **Keyed incremental DOM.** Each message owns a node keyed by `client_id`. New
  ones are appended in a single `DocumentFragment`; changed ones are patched in
  place (only two things ever change after a bubble is on screen — its delivery
  state and its seq); untouched ones are never looked at.
- **One render per frame.** Work is coalesced onto `requestAnimationFrame`, so a
  burst produces exactly one DOM update, immediately before the paint.
- **Skip the chat list when it has not changed.** A cheap signature check, since
  the sidebar changes far less often than the message list.

Plus one correctness improvement that fell out of it: autoscroll now only
follows the bottom if the user was already there. Yanking someone away from
history they are reading is worse than a missed scroll.

### The same fixes in Flutter

The Flutter client had the identical shape of bug, and worse, because its
version went through SQLite:

- `_refresh()` re-read **the entire chat** (up to 100 rows, each re-decoded from
  JSON) *and* the entire chat list on every incoming message, on the UI isolate.
- `loadChats()` was **N+1** — one query for the chats, then one "last message"
  query per chat, then a sort in Dart. Thirty chats meant thirty-one queries,
  and it ran on every message.
- `notifyListeners()` rebuilt everything under the `AnimatedBuilder`, once per
  socket frame.
- Typing frames — which arrive several times a second, per participant — each
  triggered a full rebuild.
- `notifyTyping` was called from `onChanged`, so **every keystroke became a
  WebSocket frame**: a burst of traffic on metered data and a rebuild on the
  recipient for each character.

What changed:

| | |
| --- | --- |
| `loadChats()` | N+1 → **one query**, ordered in SQLite, plus an index on `(chat_id, seq DESC, created_at DESC)` |
| Incoming message | full chat reload → **patch one message in memory** |
| `sent` ack | full chat reload → **flip one bubble's state** |
| Notifications | one per socket frame → **coalesced to one per rendered frame** |
| Typing received | full rebuild → **rebuild only on the not-typing→typing transition** |
| Typing sent | one frame per keystroke → **throttled to one per 3s** |
| `markRead` | O(n) fold over every message → **scan back from the end** |
| Startup | decoded every message of every chat → **only the chat being opened** |
| List items | no keys → **`ValueKey(clientId)`**, so elements are reused rather than rebuilt |
| `DateFormat` | constructed per bubble per rebuild → **hoisted** |

**These are not measured.** The Dart analyzes clean, which says nothing at all
about how fast it is — an analyzer is not a profiler. The Flutter changes are
reasoned from the same profile the browser client made visible, not verified on
a device. Run `flutter run --profile` with the
performance overlay on a real cheap Android before believing any of it.

A review pass over the uncompiled Dart found three bugs the first version
introduced, worth recording because they are what "unverified" actually means:

- **Batching on a microtask does not batch anything.** Every WebSocket frame
  arrives in its own event-loop turn, so a microtask fires once per message and
  the coalescing achieved nothing. It now defers to `addPostFrameCallback` —
  plus an explicit `scheduleFrame()`, because a post-frame callback never runs
  if the app is idle and no frame is pending, which would have meant messages
  silently never appearing.
- **Appending broke ordering against pending messages.** Unsent messages have no
  seq and sort last (`COALESCE(seq, MAX)` in SQLite). Blindly appending an acked
  message put it *after* a pending one. Insertion now scans back from the end —
  still O(1) for the common case, and correct when the tail is unsent.
- **`notifyListeners()` after dispose throws.** A frame callback scheduled just
  before sign-out would fire against a disposed `ChangeNotifier`. Every notify
  path is now guarded, including after each `await`.

---

## 120 frames a second

[An iPhone Pro since the 13, an iPhone 17 and an Air][promotion] draw up to 120 pictures a second:
**8.3 ms** for each. Many cheaper Android phones draw 90: 11.1 ms.

**The limits** for the prototype, with the processor slowed four times: the first picture 50 ms
after the touch (a chat 55, a long one 65, a sheet or Back under a finger 33), a usual frame
8.3, the longest 12, or 16.7 where a whole page moves. They stand in `tools/design-lab/frames.mjs`.

**How to run the check:**

```bash
export NODE_PATH=$(npm root -g)
node tools/design-lab/frames.mjs --only seen                                 # what nobody should see
node tools/design-lab/frames.mjs --platform ios --only open-,back- --budget  # times; fails over a limit
node tools/design-lab/frames.mjs --root <another copy> --only open-,back-    # another version
```

`seen` fails when a page is dark for a frame, shows something old, or is in sight while it only
waits. Times depend on the machine: the same code took half as long again a few hours later.
So a time counts only beside another version measured right after it.

**What a browser can show, and what only a phone can.** The check is Chromium. It finds work that is
too long for a frame. It knows nothing of Safari, of the glass, which the graphics chip draws, or
of a hot phone. In Safari a page under a finger [stays near 60][flag] unless this is turned off:
Settings, Apps, Safari, Advanced, Feature Flags, "Prefer Page Rendering Updates near 60fps".
The trial app counts the frames of a real phone, on a page behind its small button.

**Rules for the Flutter app**

1. Keep what asks for 120, and its tests: [`CADisableMinimumFrameDurationOnPhone`][promotion] in
   `Info.plist`, `preferHighestRefreshRate()` in `MainActivity.kt`.
2. Measure [in profile mode on a real phone][profile]: the UI and the raster thread each under 8.3 ms.
3. Move a child that is built once (`SlideTransition`, `AnimatedBuilder`). [No `setState` for every frame][practice].
4. On what moves [no `Opacity` and no `saveLayer`][practice]; corners by `borderRadius`; never animate a blur.
5. A new page first draws only what is seen, from memory. The rest waits until it has arrived.
6. Long lists are [built lazily][practice], without `shrinkWrap`. Every message has a key.
7. Photos are decoded at the size they are shown.
8. Try the first run on a phone below Android 10, where Flutter [draws in an older way][impeller].

**Not inside the limits yet**, all in the iPhone look. The middle of nine runs on a slow evening, the
version before this work in brackets:

- While the chat list scrolls and the tab bar gets small and large, the longest frame is 16 ms (27),
  and 16 frames are over 8.3 (12) where 2 are allowed.
- The first picture takes 69 ms for Back by button (208), 63 for the message menu (86), 47 for
  sending (57).

**Not confirmed.** None of this was seen in Safari or on a phone. "Most iPhones have 120 Hz" has no figures
behind it: Apple's list leaves out every iPhone up to the 16 that is not a Pro. How many people here
have such a phone, and what 120 costs in battery, is not known either.

[promotion]: https://developer.apple.com/documentation/quartzcore/optimizing-iphone-and-ipad-apps-to-support-promotion-displays
[flag]: https://github.com/WebKit/WebKit/blob/main/Source/WTF/Scripts/Preferences/UnifiedWebPreferences.yaml
[profile]: https://docs.flutter.dev/perf/ui-performance
[practice]: https://docs.flutter.dev/perf/best-practices
[impeller]: https://docs.flutter.dev/perf/impeller

---

## Gateway latency and throughput

`services/gateway/scripts/bench-throughput.mjs` runs 20 concurrent
conversations, in two phases.

**Phase 1 — latency at realistic load** (100 msg/s). This is the number that
matters. Ten thousand users sending twenty messages a day averages about 2/s;
even a twentyfold peak is around 50/s. Measuring latency at 4000/s tells you
what a saturated queue looks like, not what a user experiences.

```
ack latency  (send → server assigned a seq)     p50 3.6ms   p95 4.9ms   p99 7.3ms
end-to-end   (sender's wire → recipient's socket) p50 3.9ms   p95 5.5ms   p99 9.5ms
```

**Phase 2 — saturation.** Roughly **500–800 msg/s** on a single Node process
against one Postgres, varying run to run with whatever else the container is
doing — treat it as an order of magnitude, not a figure. Even the low end is
around **10× a busy-hour peak for 10,000 users**, so throughput is not the
constraint at this stage and optimising it further would be premature.

### What changed

The send path made about seven Postgres round trips per message. Two were
removed:

- **Membership folded into the seq allocation.** The transaction used to SELECT
  membership, then UPDATE the chat's `last_seq`. Now one statement does both —
  the row lock and the authorisation happen together, via `EXISTS` in the
  `WHERE`. Distinguishing "not a member" from "no such chat" costs a query, but
  only on the error path, which runs rarely.
- **Membership cached for the fan-out.** `getMemberIds` ran on every message,
  receipt and typing frame to answer a question that almost never changes. Now
  cached in process for 5 seconds.

The cache uses a short TTL rather than explicit invalidation, deliberately.
Correctness degrades gracefully: the worst case is that someone just added to a
group waits a few seconds for their first message, or someone just removed gets
one more. Both self-heal, and neither justifies the cross-process coupling that
precise invalidation would need.

Effect: roughly 750 → 800 msg/s saturation, and p50 end-to-end under saturation
dropped about 37%. Modest, which is the honest result — the send path was not badly written to
begin with, and the remaining cost is inherent to writing a row durably.

### Running it

The gateway's own per-connection send limit will throttle the benchmark and you
will measure the limiter instead of the server:

```bash
SEND_RATE_LIMIT=100000 SEND_RATE_WINDOW_MS=1000 pnpm dev
pnpm bench:throughput
```

---

## What is still unmeasured

| | |
| --- | --- |
| **Flutter on a device** | The changes above are reasoned, not profiled. Needs `flutter run --profile` on a cheap Android with the performance overlay. |
| **Many concurrent sockets** | The benchmark runs 40 sockets. The interesting question is thousands, and where memory per connection lands. |
| **Large groups** | Fan-out is tested at two members. A 200-member group multiplies the delivery work per message. |
| **Deep history** | Every chat in these tests is short. Scroll-back performance over tens of thousands of messages is untested, on both the server and in SQLite. |
| **Real networks** | All of this runs on loopback. The product claim is about a congested Tajik cell, and that is only provable there. |
