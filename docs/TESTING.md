# How to test Sakina

Four levels, cheapest first. The first three need nothing but Docker and Node —
no emulator, no phone. A Flutter SDK is optional: `pnpm test:flutter` skips
loudly without one, and a Claude Code on the web session installs a pinned
Flutter automatically (`.claude/hooks/session-start.sh`).

---

## 0. Start the stack

```bash
pnpm install
pnpm infra:up          # postgres + redis + minio
pnpm build
pnpm db:migrate
pnpm dev               # api :4000, gateway :4001
```

Check it came up:

```bash
curl localhost:4000/health
curl localhost:4001/health
```

The API health response tells you which mode it is in — `email_provider`,
`otp_dev_mode`, `invite_only`. With dev mode on, the verification code comes
back in the HTTP response to a caller on this machine or its own network, so
**nothing needs configuring to sign in.** Left unset, `OTP_DEV_MODE` is on only
where nothing real is configured: the development secrets, the console email
provider and the SMS stub, outside production.

---

## 1. Automated — the fastest verdict

```bash
pnpm test
```

The suites:

| Suite | What it proves |
| --- | --- |
| `pnpm test:auth` | Every Gmail and Yandex address variant lands on **one** account; non-Gmail dots stay distinct; disposable domains refused; reserved test identities work but stay contained; one device cannot farm accounts; codes, refreshes, invites and signups hold their limits when asked all at once; signing out ends the session; all other devices can be signed out at once, and of two that ask together one stays; a phone that is signed in is in the device list, also when the others were signed out while it was signing in; a sign-in that begins during a sign-out of all others comes after it; a push token moving between phones, a sign-out of all others and a ban take device rows in one order, so none of them fails because of another; a refused refresh says why (another device and its name, this one, expired, banned while the ban stands) only for the session's own last token; the name of a device is one short line; a new account has no name, and no part of its address reaches another account. Needs the gateway too, and the server's `DATABASE_URL`. |
| `pnpm test:people` | Name, about and @name, and finding one person. A refused change saves nothing; people and channels share one set of @names, one winner when claimed at once; a name given up is kept for 30 days for its holder, and for a channel that person names; "free" means the next request succeeds; only the whole @name or a current link finds anyone, and the card has four fields; `/people/:id` answers only for someone you can already see; own devices and direct contacts hear of a change; no link token is written to the log; every limit, with the daily ones on @names for channels and on people written to first. Needs api and gateway, and the server's `DATABASE_URL` and `REDIS_URL`. |
| `pnpm test:safety` | Blocking, reporting and the word list. After a block there is no new direct chat, message, upload ticket or typing, and the blocked person is added to no room of the blocker's by them; what they see does not change; groups both are in go on as before; a report keeps the thing as it was, one open report for each person, thing and reason, within its limits; `pnpm reports` lists, shows and closes; listed words are refused in names and open titles and appear in no log. Needs api and gateway, and the server's `DATABASE_URL`, `REDIS_URL` and `JWT_SECRET`. It starts an API of its own for the word list. |
| `pnpm test:bans` | A banned user with a **new email on the same handset** is refused. Also asserts the honest limits — a factory reset gets through. The code email has, in each language, the line under the code that says to tell nobody, and the text message is unchanged; a code asked for again too soon says how many seconds are left, in the body and in `Retry-After`. It starts a mail endpoint and an API with a cooldown of its own. |
| `pnpm test:messaging` | Two users exchange Tajik text; a retried send whose ack was lost does **not** duplicate; a client that went offline catches up; non-members are refused. The other side's read point is in the chat list after a restart (the furthest other member in a group, none in a channel, nobody who has only just joined); a read sent over HTTP reaches the same people as one over the socket; a refused message comes back with its number; an app too old is told `update_required`. |
| `pnpm test:social` | Groups, channels and attachments. A channel subscriber is refused at **every** entry point, not just shown a hidden composer; a removed member loses history *and* media; a key from one chat cannot be redeemed for another; `text/html` and SVG are refused outright; a title and a description are stored with nothing in them that cannot be seen; a full upload round trip returns the same bytes; mute, pin and archive reach the member's other devices and nobody else, an archived chat returns with the next message unless muted, within 600 changes an hour; whoever joins or comes back starts with the history read. Needs `STORAGE_PROVIDER=local` and the gateway. |
| `pnpm test:l10n` | 8 checks. Every user-facing string exists in all three languages; every key the UI asks for is defined — `t()` returns the key itself on a miss, so a typo ships as a button labelled `chanel_name`; the six Tajik characters appear in real copy; no key is defined twice — a duplicate is a Dart compile error but a silent overwrite in the JavaScript that reads the table, which is exactly how one shipped. |
| `pnpm test:motion` | 7 checks. Every animating file reaches the reduce-motion gate; every duration comes from the vocabulary in `motion.dart` rather than being written at the call site; the gate returns exactly `Duration.zero`, because shortening an animation is not disabling it. Verified to catch both failure modes by deliberately introducing each. |
| `pnpm test:dart` | 4 checks. Imports resolve, packages are declared, brackets balance, no Sakina-named symbol is referenced but undefined. Runs anywhere in about a second with no toolchain. Not a compiler — that is `test:flutter`'s job. |
| `pnpm test:boundaries` | 5 checks. No section imports a sibling; nothing outside the sections tree reaches into one; the sign-in flow is sealed in both directions; every section directory is in the registry. See `docs/BOUNDARIES.md` for why this is checked rather than agreed. |
| `pnpm test:design` | 2 checks. Colour literals appear only in `theme.dart`, and the palette is reachable from the context. Catches the quiet permanent failure where a hex typed into a widget stops tracking the theme. |
| `pnpm test:flutter` | The real thing: `flutter analyze` over `apps/mobile`, which sees types, lints, deprecations and per-file imports. Skips with a loud banner and exit 0 where there is no SDK, because a missing toolchain is a fact about the machine and a suite that goes red for that teaches people to ignore red. |
| `pnpm test:push` | A device with the app **closed** gets a notification; a device with it **open** does not; the sender is never notified of their own message; no message text appears in the payload; a dead token is retired rather than retried forever. A muted chat sends nothing to the person who muted it and still notifies the others, also for a job queued before the mute; each device is told in the language it named, Russian when it named none. Needs the worker running with `PUSH_PROVIDER=console`, and the servers' `REDIS_URL`. |

Each prints a tick per check and exits non-zero on failure. Run them after any
change to auth or the protocol.

Two more that are not in `pnpm test` because they need a browser:

| | |
| --- | --- |
| `pnpm test:devices` | 16 checks. The layout at 31 real device sizes — iPhone 11 through 17, Galaxy S/A/Fold/Flip, tablets — including a real browser at every viewport. See [`DEVICES.md`](DEVICES.md) |
| `pnpm test:browser` | 13 checks. Two real browser tabs exchanging messages |

**The server configuration the suites expect.** They assert real limits, so the
server has to be running with the limits they assert. `test:auth` checks that one
device *cannot* farm accounts, which means `MAX_SIGNUPS_PER_DEVICE` must be at
its default of 3 — but the same suite creates dozens of accounts from one
address, so the per-IP ceiling and the ceiling on code requests per network have
to be lifted and the resend cooldown turned off:

```bash
MAX_SIGNUPS_PER_DEVICE=3 MAX_SIGNUPS_PER_IP=1000000 \
OTP_RESEND_COOLDOWN_SECONDS=0 OTP_REQUESTS_PER_IP_PER_HOUR=1000000 \
TEST_IDENTITIES="qa@sakina.tj:000000" STORAGE_PROVIDER=local pnpm dev
```

`test:bans`, `test:auth`, `test:people` and `test:safety` also read the database
themselves (all but `test:auth` Redis too), so give them the same `DATABASE_URL`
and `REDIS_URL` as the server, `test:bans` the same `OTP_PEPPER`, and
`test:safety` the same `JWT_SECRET`. `test:push` queues one job itself, so it
needs the same `REDIS_URL` too.

**The word list.** `BLOCKED_WORDS_FILE` names a UTF-8 file outside the
repository, one word or phrase per line, `#` for comments. The servers under test
need none: `test:safety` writes a file of made-up words for its own API. Set but
unreadable, the API does not start and names the setting; at start it logs how
many entries it loaded, never which.

`test:auth` makes one wrong guess on the reserved identity each run, and one
network is allowed ten an hour. After that its reserved-identity checks answer
429: wait, or delete the `sakina:limit:reserved:*` keys on your own test Redis.

Getting this wrong produces two failures that look like regressions and are not:
a reserved identity that cannot sign in (no `TEST_IDENTITIES`) and an
anti-abuse limit that never fires (per-device raised). Both are the suite
correctly reporting that the server is not configured the way it claims.

---

## 2. By hand, in a browser — the one you actually want

The automated suites prove the protocol. This one lets you *see* it.

```bash
pnpm dev:client        # serves tools/dev-client on :4002
```

Open **http://localhost:4002 in two tabs** (use one normal tab and one private
window — sessions are per-tab so each is a separate device).

1. Sign in on each tab with a different email. Any address works; the code is
   filled in automatically.
2. On tab one, press **copy my id**.
3. On tab two, paste it into *paste a user id* and press **+**.
4. Type. Messages appear on the other tab instantly.

![Two browser tabs chatting in Tajik](../tools/dev-client/screenshot.png)

Things worth trying, because they are the claims the whole architecture rests on:

| Try this | What should happen |
| --- | --- |
| Send a message | The bubble appears **before** the server replies (clock → tick) |
| Watch the `seq` under each bubble | 1, 2, 3 — gapless, identical on both sides |
| Open devtools → Network → set **Offline**, then send | The bubble stays, marked pending. Go back online: it sends. |
| Close one tab, send several messages, reopen it | Everything missed arrives on reconnect |
| Stop the gateway (`Ctrl-C`), watch the status pill | Goes to `offline`, reconnects on its own with backoff |
| Sign in on a **third** tab with the same email | Both tabs get the message — multi-device |

To drive that automatically in real Chromium:

```bash
pnpm add -Dw playwright     # not a repo dependency — it pulls a browser download
pnpm test:browser
```

It opens two browser contexts, signs in as two users, exchanges Tajik messages,
kills one socket mid-conversation and asserts the missed message arrives on
reconnect.

> The dev client is a **test harness, not the product**. It is deliberately
> plain and it is not what users will see — the real client is `apps/mobile`.

---

## 3. Poking the API directly

Useful when you want to see the shape of a response.

```bash
# request a code (dev mode returns it)
curl -s localhost:4000/v1/auth/otp/request \
  -H 'content-type: application/json' \
  -d '{"identity":{"kind":"email","value":"you@example.com"},"locale":"tg"}'

# sign in with it
curl -s localhost:4000/v1/auth/otp/verify \
  -H 'content-type: application/json' \
  -d '{"identity":{"kind":"email","value":"you@example.com"},
       "code":"123456",
       "device":{"device_id":"'"$(uuidgen)"'","platform":"android","name":"curl"}}'
```

Testing on a real handset, where the app swallows the JSON and you never see the
code:

```bash
curl -s localhost:4000/v1/auth/dev/inbox
```

That route only exists while `OTP_DEV_MODE=true`, and the API refuses to boot
with that on in production — so in production it is absent rather than guarded.

### Switching modes

Restart the API with different env to exercise other paths:

```bash
REQUIRE_INVITE=true pnpm dev          # signup now needs an invite code
OTP_DEV_MODE=false pnpm dev           # dev_code gone, dev inbox 404s
ALLOWED_EMAIL_DOMAINS=tnu.tj pnpm dev # university-only pilot
```

---

## 4. The Flutter app — the real client

**It analyzes clean. It has never run.** Those are different claims and the gap
between them is most of the risk left in this project.

What is true: `flutter analyze` reports nothing, the dependencies resolve, and
the tree compiles far enough for `dart2js` to reach a single line it cannot
represent — `_pendingSortKey` in `chat_repository.dart`, which is deliberately
int64 max to mirror a `COALESCE` in SQLite and is perfectly valid on the two
platforms we actually ship to.

What is not true, and should not be implied: it has never been built for Android
or iOS, never installed, never launched, and no human has watched a single frame
of it. The backend it talks to is verified by the suites above; the client is
verified only by a type checker.

For a long time this section said "this has never been compiled", which was
accurate — there was no SDK. The first analyzer run after one arrived found five
compile errors and an `intl` constraint that could never have resolved against
`flutter_localizations`. Assume the same is true of anything below this line
that a machine has not checked.

```bash
cd apps/mobile
flutter create . --platforms=android,ios --org tj.sakina --project-name sakina
flutter pub get
flutter analyze          # or `pnpm test:flutter` from the repo root

# Android emulator: 10.0.2.2 is the host machine
flutter run \
  --dart-define=API_URL=http://10.0.2.2:4000 \
  --dart-define=WS_URL=ws://10.0.2.2:4001/ws
```

On a physical phone, use your machine's LAN IP instead of `10.0.2.2`, and make
sure the phone is on the same wifi.

The single most important thing to test here is **not** in any automated suite:
**how it behaves on a real bad connection.** Turn on airplane mode mid-send.
Walk into a lift. Switch from wifi to mobile data mid-conversation. That is the
product claim, and it is only provable on real hardware on a real network.

---

## 5. Performance

```bash
pnpm bench:throughput   # gateway latency at realistic load, plus saturation
pnpm bench:fps          # frame rate under a burst, at 4x CPU throttle
```

Both have a pass/fail bar rather than just printing numbers. Full write-up,
including the before-and-after of the 60fps work, in
[`docs/PERFORMANCE.md`](PERFORMANCE.md).

---

## What cannot be tested yet

Being straight about the gaps, because a green test run can otherwise read as
"finished":

| | Status |
| --- | --- |
| **Push on a real handset** | The server path is built and tested end to end with a recording provider. What is untested is FCM and APNs themselves, which needs a Firebase project and a physical phone — see `docs/PUSH.md`. |
| **Calls** | Not built. Design in `docs/CALLS.md`. |
| **Media, groups, stickers** | Not built. M1. |
| **Device attestation** | Server side done and tested. The Flutter client does not yet collect ANDROID_ID or DeviceCheck tokens — see `docs/BANS.md`. |
| **Flutter frame rate on a device** | The client optimisations are reasoned from the browser profile, not measured. An analyzer is not a profiler. Needs `flutter run --profile` on a cheap Android. |
| **Load beyond 40 sockets** | The throughput benchmark runs 20 chats. Thousands of concurrent connections, large groups, and deep history are all untested — see `docs/PERFORMANCE.md`. |
| **Real network conditions** | Only testable on a phone in Tajikistan on a real cell. This is the one that matters most and the one this environment cannot reach. |
