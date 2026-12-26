# Telegram: interface behaviour, screen by screen

Checked 2026-12-26, then corrected the same day by the senior against the same
sources. Notes in our own words. Nobody on this pass saw the app run.

## Evidence key

| Tag | Source |
| --- | --- |
| [S] | Android string table, `DrKLO/Telegram` master, `TMessagesProj/src/main/res/values/strings.xml`, app version 13.4.6 (code 7421, from `gradle.properties`). Shows that a state or setting exists, not how it looks or who gets it. |
| [C] | Android source, same branch and date. |
| [D] | Desktop changelog, `telegramdesktop/tdesktop` `dev/changelog.txt`, newest entry 7.5.4 (22.12.26). Desktop behaviour, not proof of mobile. |
| [P] | Third-party press. Weaker evidence. |
| [I] | Inference or general familiarity. Not verified. |

"Feels good" and "trips people up" lines are our judgement, not findings.

## The frame: bottom tabs

- Four bottom tabs: Chats, Contacts, Settings, Profile. Long-pressing a tab opens
  shortcuts (folders on Chats, accounts on Profile) [C `MainTabsActivity`].
- When News is on it takes the first slot, pushes Chats to second and removes
  Contacts. A Calls tab is off by default, replaces Settings when turned on, and
  cannot appear together with News. Until then recent calls are a row near the
  top of Contacts [C `MainTabsActivity`, `MessagesController.callsTabShown`,
  `ContactsAdapter`].
- February 2026 (12.4): Android was redesigned with translucent "glass" surfaces
  and this bottom bar, replacing the side drawer; reception was mixed
  [P: [9to5Google](https://9to5google.com/2026/02/07/telegram-for-android-redesign-goes-all-in-on-liquid-glass-rolling-out-now/),
  [Android Headlines](https://www.androidheadlines.com/2026/02/telegram-for-android-embraces-liquid-glass-design-but-receives-mixed-reactions.html)].
- December 2026: a News tab of channel posts. The built-in default gives it to
  Premium accounts only; the server can change that [C `AppGlobalConfig`
  `news_feed`; D 7.5; P: [Mezha](https://mezha.ua/en/news/telegram-news-feed-317796/)].

For Sakina: borrow the arrangement, not the glass. `DIRECTION.md` already bans
blur and a floating pill bar.

## Chat list

**Rows and states**
- Sees: picture, name, preview, time, unread count, marks for mute, pin, mention
  and reaction, a "draft" preview, an online dot [C `DialogCell`; S]. The row is
  two lines by default, or three if the user chooses, counting the name: so one
  line of preview at 70 dp, or two at 76 dp (one if a sender's name takes the
  other) [S; C]. Typing, recording and sending-a-file replace the preview or
  subtitle [S].
- Own last message: clock (sending), error mark (failed), one tick (on the
  server), two ticks (read). There is no separate "delivered" step. Channel posts
  count as read at once [C `DialogCell`].
- Feels good: the whole story of your last message is readable without opening.
- Trips people up: up to half a dozen small marks in one row, none labelled.

**Swipe**
- Swipe left does one configurable action: pin, mark read, archive, mute, delete
  or change folder [S; C]. With no choice made, it changes folder if you have
  folders and archives if you do not [C `SharedConfig.getChatSwipeAction`].
- Feels good: an undo bar follows archive instead of a confirmation [C; S].
- Trips people up: the same gesture silently changes meaning the day the first
  folder exists.

**Long-press and selection**
- Long-press on the picture peeks at the chat without opening it; long-press
  elsewhere on the row starts multi-selection with actions in the header [C
  `DialogsActivity.onItemLongClick`]. Desktop gained multi-select in 7.5.4 [D].
- Feels good: peeking does not mark anything as read [C: `ChatActivity` skips the
  read call in preview mode].
- Trips people up: two different results a few millimetres apart.

**Folders**
- Tabs across the list, include/exclude rules, recommended folders, unread-only
  and not-muted filters, a long-press route to edit [S].
- Feels good: family and work split without leaving the screen.
- Trips people up: rules (types plus exceptions) read like a mail filter.

**Archive and pin**
- The archive is a row at the top that can be swiped away; pulling the list down
  past a threshold brings it back, with a "keep pulling / let go" prompt [S; C].
  A new message pulls an archived chat out if its notifications are on; muted
  ones stay; settings can override [S]. Pinned chats stay on top, with a limit [S].
- Feels good: hiding is reversible and explained on first use [S].
- Trips people up: a hidden archive looks like a deleted chat.

**Search**
- One field; result tabs for chats, messages and each media type, public posts,
  apps; recent searches that can be removed one by one [S; C; D 7.3.4].
  No-result states suggest a new query [S].
- Feels good: finds a person, a message or a file from the same place.
- Trips people up: your own contacts and strangers' public channels share a
  result list.

## Conversation

**Bubbles, ticks, header**
- Outgoing and incoming bubbles, time and "edited" mark inside, ticks on your own
  [S; layout I]. Header shows name and a subtitle: online, last seen (exact, or
  only "recently / week / month / long ago"), typing, recording, sending [S].
  Groups of up to 100 can list who has seen a message; one-to-one can show when
  it was read. Both for 7 days. The numbers are defaults the server can change
  [C `AppGlobalConfig`; S].
- Feels good: the subtitle says why a reply is not here yet.
- Trips people up: vague last-seen wording reads as a fault.

**Date and unread lines, scrolling**
- Date separators, a date that floats while scrolling, a line above the first
  unread message, jump to a chosen date [S; C `floatingDateView`].
- A button returns to the newest message with an unread count and its own loading
  state; separate buttons jump to mentions, reactions and poll votes [C].
- Pinned messages sit in a bar under the header; several can be stepped through,
  and the bar can be hidden [S].
- Feels good: you reopen a busy group exactly where you stopped.
- Trips people up: up to several stacked round buttons with numbers.

**Reply and jump**
- Swipe a message left to reply; it is taught by a one-time hint [S]. It starts
  after about 4 mm of mostly horizontal movement [C]. You can quote part of a
  message or reply in another chat [S]. Tapping a quote scrolls to the original
  and highlights it; a missing original says so [C; S].
- Feels good: jump plus highlight answers "which message?" instantly.
- Trips people up: quoting part of a message needs text selection handles.

**Reactions and message menu**
- Double-tap adds the user's default reaction [C `onDoubleTap`; S]. A single tap
  on a message brings reactions and a menu: reply, copy, forward, pin, edit,
  delete, translate, report, depending on rights. A long-press does not: it
  selects the message, and dragging on selects more [C `createMenu`,
  `startMultiselect`; S].
- Sending: the menu offers cancel. Failed: retry or delete. These open on either
  kind of press [C].
- Delete offers "also for the other person / everyone" [S].
- Feels good: failure keeps the message in place with a retry.
- Trips people up: a shaky thumb double-taps and reacts by accident; the menu is
  long.

**Selection**
- Long-press one, then tap others; count and actions in the header. Text inside a
  message can be selected separately, with a hint [S].
- Feels good: forward or delete many at once.
- Trips people up: message selection and text selection are two modes.

**Composer**
- Emoji/sticker switch, text field, attach, and one button that is mic when empty
  and send once there is text [S; C; arrangement I]. Long-press send: silent or
  scheduled, including "when they are online" [S]. Drafts are kept and shown in
  the list [S; C]. Desktop now animates sent text into its bubble [D 7.3.4].
- Feels good: send-when-online.
- Trips people up: everything useful is behind an unannounced long-press.

**Voice recording**
- Hold the mic to record; release to send. Slide left to cancel: the travel is
  35% of the chat's width, at most 140 dp (126 dp on a 360 dp phone). Releasing
  past 55% of it cancels; reaching the end cancels without releasing [C]. Slide
  up to lock hands-free; a tooltip for this is shown the first three times [C; S]. Under 0.7 s nothing is sent [C `MediaController`].
  Leaving a recording asks before discarding [S]. A short tap switches the button
  to video-message mode [S; C]. Trimming before send and one-time playback exist
  [D 6.7; S]. The app says voice messages are always auto-downloaded [S]; the code
  does so up to 512 KB, and not when auto-download is switched off for that
  network [C `DownloadController`].
- Feels good: one thumb, no screen change, lock when the message gets long.
- Trips people up: a mistimed tap turns the mic into a camera.

**Attachments**
- A bottom sheet with gallery, file, location, poll, contact, music [S; sheet and
  its layout I]. Photos can go compressed or as files [S].
- Feels good: recent photos at hand [I].
- Trips people up: "as photo or as file" decides quality and megabytes, and the
  words do not say so.

## Profile and shared media

- Picture, name, status, phone or username, bio; message, mute and call actions;
  tabs for media, files, links, voice, music, common groups [S; layout I]. Each
  empty tab says what will collect there [S]. Media has a draggable fast
  scroller [S].
- Feels good: "that photo from Tuesday" has one obvious place.
- Trips people up: six or more tabs that scroll sideways.

## Groups and channels

- Group and channel are separate creations; public (searchable, has a link) or
  private (invite link only) [S]. Member permissions are a long list of switches,
  plus admins, slow mode, topics, comments on channel posts [S]. A locked
  composer states why and until when [S]. Communities, which hold several groups
  and channels, arrived in July 2026 [D 7.0, 7.0.1; S].
- Feels good: a restriction is explained where you would type.
- Trips people up: group, channel, community, topic: four containers to tell apart.

## Calls

- States named to the user: requesting, waiting, ringing, exchanging keys,
  connecting, reconnecting, weak network, busy, failed, offline [S]. Mute,
  speaker, camera flip; an incompatible or old app on the other side is said
  plainly [S]. "Use less data": never, mobile only, roaming only, always [S].
  The calls tab is optional and off by default [C `UserConfig`].
- Feels good: weak network and reconnecting are said, not just heard.
- Trips people up: encryption-key status is noise to most callers.

## Settings tree

- One list, in this order: account; chat settings; privacy and security;
  notifications; data and storage; folders; devices; power saving; language. Then
  the paid block (Premium, Stars, business, gifts), then help: ask a question,
  FAQ, features, privacy policy. Each row has a coloured icon tile and most have a
  second line saying what is inside. A Money row can sit above everything [C
  `SettingsActivity`]. Settings search remembers recent entries (desktop) [D
  6.7.6].
- Privacy: last seen for everybody, contacts or nobody, plus per-person
  exceptions and Premium variants; passcode; two-step password; blocked list;
  auto-delete; end other sessions [S].
- Feels good: search, and exceptions for one relative or one boss.
- Trips people up: depth; a paid tier woven into privacy choices.

## Storage and data usage

- Auto-download switched per network (mobile, Wi-Fi, roaming), per media type and
  chat type, with size caps and Low / Medium / High / Custom presets [S].
- Built-in defaults [C `DownloadController`; the server may override them]: on
  mobile data, Medium: photos of any size, videos up to 10 MB and files up to
  1 MB; Wi-Fi: videos 15 MB, files 3 MB; roaming: photos only. On mobile and Wi-Fi
  a video over the limit still has its beginning fetched in advance.
- Storage screen shows space used, clears cache, limits cache size and age; a
  low-disk warning leads there; data counters split by network [S].
- Feels good: it promises cleared media can be downloaded again, so clearing is
  safe [S].
- Trips people up: the defaults spend megabytes before the person has found this
  screen; the controls are a three-level matrix.

## Appearance

- Message text size, bubble corner radius, theme colour, wallpaper, two- or
  three-line list, night mode (off, scheduled, sunset, brightness-adaptive), app
  icon [S]. Power saving switches off animations, autoplay, blur and particles
  one by one, or automatically below a battery level [S].
- Feels good: text size previews on a sample conversation [I].
- Trips people up: on a weak phone the fix for stutter is filed under battery.

## Sign-in

- Before anything else, six sliding pages about the product and one button [C
  `IntroActivity`; S].
- Language offer, phone number with country, "is this right?" check, or a passkey
  instead of a number [S; C]. It also asks to receive calls and read the call log
  so the code can fill itself in [S]. Code by
  message to another signed-in device, SMS, call with countdown, missed call,
  email and other routes [S; C `LoginActivity`]. Two-step password if set; new
  users give a first name (required), last name, picture [S]. Contacts permission
  is explained first and can be skipped [S].
- Feels good: every wait has a countdown and a next option.
- Trips people up: the code goes to Telegram on another device, and the person
  waits for an SMS that will not come.

## Empty, loading, offline

- New account: a welcome and a pointer to the compose button. With ten chats or
  fewer, the list continues with the person's contacts, so it is not empty for
  long [C `DialogsAdapter`]. Empty chat: a note
  and a greeting sticker to send with one tap. Empty calls, media tabs, folders
  and searches each have their own text [S].
- Loading: shimmering placeholder rows [C `FlickerLoadingView`; appearance I].
- Offline: waiting for network, connecting, connecting to proxy, updating are
  separate states [S]; shown in the header [I]. Proxy setup is built in [S].
- Feels good: the app stays readable and names what it is waiting for.
- Trips people up: "updating" and "connecting" mean nothing different to most
  people; neither says how old the list is.

## Not verified without seeing the app

- Any layout, size, colour, corner or spacing beyond the few numbers marked [C].
- Motion, haptics, timing and frame rate, above all on a cheap Android.
- Order and grouping of the attachment sheet, message menu and profile tabs on
  screen.
- Which features a new, free account in Tajikistan or Russia actually gets
  (News, Premium prompts, stories, gifts are server-controlled).
- iOS, entirely. Desktop notes are not evidence for mobile.

See [`VISUAL-CAPTURE.md`](VISUAL-CAPTURE.md) for how to close these gaps.
