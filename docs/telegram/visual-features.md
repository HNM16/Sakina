# Telegram core messaging: how it behaves, seen in Telegram's own demo clips

Checked 2026-12-26. About flows: what the finger does and what answers it.
`features-visual.md` covers screens and source code; where they disagree about
what Android does today, trust the source code, because these clips are old.

## How to read this

- **Sources** are Telegram blog posts, tagged `[post YYYY-MM]`; the table at the
  end gives each address. Behaviour described comes from looking at frames of the
  post's video or picture, unless marked **(post)** = only the text says it, or
  **(inferred)** = our guess.
- **Dates matter.** A clip shows the app as published. Treat looks as history and
  the order of states as the useful part.
- **Timings** are read off video timestamps, sampled about every 40 to 150 ms.
  The clips are edited demos, so take them as rough proportions, not
  measurements of the app.
- **Trips** lines are our judgement about a first-time smartphone user. Nobody
  here used the app or watched anyone use it.
- Labels are described, not quoted. No sound or vibration can be seen in a clip.
- Corrected the same day by the senior from the same frames; see the end.

## The ten to get right

Marked **★n** below. This ranking is our judgement.

1. Swipe a message to reply; tap a quote to go back to the original.
2. The message menu (Android: tap. iPhone: hold).
3. Selecting several messages.
4. Recording voice: hold, slide away to cancel, slide up to lock.
5. Listening to voice, with a player that follows you and a speed button.
6. Sending photos and files, and seeing the size before downloading.
7. Unread divider and the jump-to-bottom button with a count.
8. Reactions.
9. Swiping a chat row, with visible proof of where it went.
10. Deleting: who it is deleted for, and a way back.

---

## Writing and reading messages

### Swipe to reply ★1 `[themes 2017-12]` (iPhone)

- **Gesture:** drag one message leftwards.
- **States:** only that message moves, together with its own avatar if it carries
  one; its neighbours stay. A round reply arrow appears at the right edge, grows past its size and settles
  (a "you have gone far enough" pop, **inferred**). On release the message
  returns; a reply strip (author, one line of the original, close cross) rises
  with the keyboard, which opens by itself. About a quarter of a second from
  release to ready.
- **Back out:** the cross on the strip.
- **Trips:** nothing on screen says the gesture exists. Keep a Reply row in the
  menu as the visible route.

### Reply quotes ★1 `[replies 2023-10]` (iPhone)

- **Path:** open the message menu, then select words inside the lifted message; a
  small toolbar offers quoting them. The reply strip says it is a quote and shows
  the chosen words. The sent bubble carries a tinted block: author, thumbnail if
  any, the quoted line.
- **Tap the quote:** the chat scrolls up to the original (about 0.3 s), the whole
  bubble tints, then the tint shrinks to just the quoted words and fades.
- **Reply elsewhere:** tapping the reply strip leads to a chat picker; the strip
  then also names the source chat.
- **Far jumps** `[hidden-media 2022-12]` (Android): the tapped quote shimmers,
  and if loading takes time the jump-to-bottom button turns into a spinning ring.
- **Back out:** cross on the strip. After a jump, the down button returns you.
- **Trips:** selecting part of a message inside a held menu is very hard on a
  small cracked screen. Whole-message reply must never depend on it.

### Message menu ★2 `[reactions 2021-12]` `[options 2019-09]` (iPhone)

- **Gesture:** **(post, `[reactions]`)** Android: a single tap on the message.
  iPhone: press and hold.
- **States:** everything else blurs; the message stays sharp; a strip of
  reaction emoji appears above it and a vertical list below: reply, copy, pin,
  forward, delete (red), then select, set apart. In groups a row above the list
  shows how many reacted, with faces.
- **Text selection** works on the lifted message while the list stays open
  `[options]`.
- **Back out:** tap outside. Android back **(inferred)**.
- **Trips:** one tap opening a menu surprises people who tap to "wake" a screen.
  The two platforms differ, so one tutorial picture cannot serve both.

### Selecting several ★3 `[archive 2019-05]` (Android)

- **Gesture:** hold a message.
- **States:** header turns into a selection bar within about 0.2 s: cross, count,
  copy, forward, delete. Empty circles slide in beside every message; the held
  one gets a filled green tick. The text box is replaced by two large buttons,
  reply and forward; reply goes away from the second selection. Further taps
  toggle; the count rolls. Each photo in an album has its own circle, and a
  chosen photo shrinks inside a pale frame.
- **Back out:** the cross.
- **Trips:** once in this mode every tap selects, so someone who held by accident
  thinks the chat has stopped working.

### Reactions ★8 `[reactions 2021-12]` `[reactions2 2022-01]` (iPhone)

- **Quick:** double tap sends the default reaction **(post)**; a settings page
  lets you pick which and try it on a sample bubble.
- **From menu:** tap an emoji. The menu closes (about 0.15 s), the emoji flies
  into place under the message (about 0.3 s), bursts (about 1 s), and stays as a
  chip with a count. Your own chip is filled with the accent; others are pale.
- **Hold** an emoji in the strip for a much larger effect.
- **Unseen reactions:** a heart button with a count appears above the
  jump-to-bottom button and takes you to them; the chat row carries a heart
  badge.
- **Back out:** tap your filled chip to remove it **(inferred)**.
- **Trips:** double taps happen by accident and are then visible to the other
  person.

## Voice

### Recording ★4 `[saved 2024-01]` `[trim 2025-06]` `[video-msg 2017-05]`

- **Gesture:** hold the microphone. A tap does not record: it switches between
  voice and round video, and a tooltip says so (Android, `[folders 2020-03]`
  clip).
- **Held:** within a fraction of a second the button swells under the thumb; the
  text box becomes a red dot, a running timer and a slide-left-to-cancel hint; a
  small padlock with an up arrow floats above.
- **Lock:** drag up. The button follows the finger, the padlock closes and
  becomes a pause button, the big button turns into send, and the cancel hint
  becomes a tappable Cancel. A "play once" toggle appears too.
- **Release without locking:** sends at once **(post `[video-msg]`)**.
- **Pause:** the bar becomes a preview: bin, play, waveform with a trim handle at
  each end, length, send; a microphone button above records more. Dragging the
  handles dims the cut parts and the length updates.
- **Back out:** slide left before locking; Cancel or the bin afterwards. No
  confirmation seen.
- **Trips:** letting go sends, so a first try often sends half a second of noise.
  "Hold", "slide left" and "slide up" are three gestures on one button. An older
  person may tap, see a camera icon appear, and not know how to get the
  microphone back.

### Listening and speed ★5 `[2x 2018-06]` `[speed 2023-03]`

- Playing puts a mini player under the header: pause, who and when, speed badge,
  close. It is the handle for the sound once the message scrolls away.
- Tap the badge to step through speeds; a short notice at the bottom says the new
  speed in words. Hold the badge for a slider and preset list (0.2x to 2.5x).
- **(post `[voice-admin 2021-03]`)** long voice messages resume where you left.
- **Not heard yet** (seen in `[2x]`): a dot after the length, and the waveform in
  full colour. Heard: no dot, pale waveform.
- **Trips:** a badge reading 1.5x or 2x means nothing to many; the written notice
  is what saves it.

### Play once `[saved 2024-01]` (iPhone)

- Sender: lock the recording, tap the "1" button; one tooltip says what tapping
  will do, a second confirms it is on.
- Receiver: the bubble's play button carries a small 1. Tapping opens a blurred
  full screen with only that bubble, a line saying it plays once, and one button
  to close and delete. The waveform dissolves as it plays. A grey line stays
  saying the message has expired.
- **Trips:** closing by mistake destroys it.

## Photos and files ★6

### Sending `[silent 2019-08]` `[albums 2017-11]` (Android)

- Paperclip opens a half-height sheet: camera tile first, recent photos in a
  grid, a row of types below (gallery, file, location, contact).
- Tap a tile's circle: it shrinks and gets its order number; the sheet grows,
  shows how many are chosen, the bottom row becomes a caption box and a send
  button with a count.
- Send: the sheet drops (under 0.2 s) and the photos are already in the chat as
  one album with time and one tick.
- **Back out:** drag the sheet down or tap above it **(inferred)**; tap a circle
  again to unpick.
- **Quality** `[trim 2025-06]`: a small HD button in the editor; switching it on
  shows a written notice. A file option sends the original **(post)**.
- **Trips:** the circle picks, the picture itself opens. People tap the picture.

### Receiving `[permissions 2019-01]` `[storage 2022-12]`

- A photo not yet downloaded is a blurred miniature with a down arrow and **no
  size**. Tap: the arrow becomes a cross inside a filling ring; tap again cancels;
  then the sharp picture.
- A video shows length and size on the thumbnail before download, then
  "so far of total" while loading.
- A file row shows icon, name and size, with a download arrow (seen in
  `[pins 2020-10]`).
- **Trips:** a photo never says what it costs. Videos and files do, which is
  exactly what our users need. Stating it on photos too would be ours.

## Moving through a chat

### Unread and jump to bottom ★7

- Scrolling up brings a round down-arrow button above the text box, with a blue
  count if new messages wait; one tap returns `[edit 2016-05]`.
- A full-width strip marks where unread messages begin (seen in
  `[reactions2 2022-01]`).
- **(post `[unsend 2017-01]`, `[edit]`)** reopening a chat restores your scroll
  position.
- **(post `[reactions2]`)** hold the back button to choose a recently visited chat.
- **Trips:** the arrow is wordless but conventional.

### Date bar and jump to date

- A date pill floats at the top while scrolling `[unsend 2017-01]`.
- **(post `[ios5 2018-10]`)** tapping it goes to that day's first message.
  Later `[devices 2021-12]` it opens a calendar sheet from below: days with media
  show a round thumbnail, future days are grey.
- From search: a calendar button beside the result arrows opens a date picker
  with cancel and jump buttons `[instant-view 2016-11]`.
- **Back out:** close or cancel.
- **Trips:** the pill does not look tappable.

### Pinned messages `[pins 2020-10]` (iPhone)

- A bar under the header shows the latest pin, with a number if there are several
  and a thumbnail for media.
- Tap: jumps to it, and the bar moves on to the next older pin, so repeated taps
  walk back through them. A small segmented line at its left shows position.
- A list button at the right opens all pins as a page; each has a jump arrow;
  a button at the bottom hides pins for you.
- **Back out:** close on the list.
- **Trips:** after tapping, the bar shows a different message than the one you
  are now reading.

## Sending later or quietly `[silent 2019-08]` `[options 2019-09]` (iPhone)

- **Gesture:** hold send. The chat blurs, your text lifts as a bubble, and a
  short menu appears: send silently, schedule. Silent sends at once with one
  tick; the receiver's notification shows a crossed bell.
- Schedule opens a sheet with date and time wheels and one big button whose label
  states the result, for example tomorrow at 10:00. You land on a separate
  scheduled list with a date heading.
- **Back out:** tap outside the menu; cancel on the sheet; back from the list.
- **Trips:** hold-to-reveal is invisible. The button that states the time is
  worth copying. For a family two time zones apart it should state both clocks.

## Chat list

### Swiping a row ★9 `[archive 2019-05]` `[voice-admin 2021-03]` `[mark 2018-06]` `[permissions 2019-01]`

- **Android, one action, swipe left:** a blue panel with icon and word slides
  out. Past the commit point a grey circle spreads from the icon and recolours
  the panel. On release the row leaves, the gap closes (about 0.15 s), the
  archive row's preview cross-fades to include the chat and its count goes up,
  and a dark notice slides up from the bottom with an explanation. No undo button
  is visible in this 2019 clip; current source has one (see
  `features-visual.md`).
- A settings control picks which action (change folder, pin, read, archive,
  mute, delete), each with its own colour and word, delete in red.
- **iPhone:** left reveals pin, mute, delete; right marks read or unread (an
  unread mark is a dot with no number).
- **Back out:** drag back before release; undo after.
- **Trips:** swipes meant as scrolling. The explanation in the notice is what
  stops "my chat vanished".

### Archive and folders `[archive 2019-05]` `[folders 2020-03]`

- The archive is one row at the top. Swipe it left to hide it (the notice says to
  pull down to get it back); pulling down returns it, greyed. Notifications bring
  archived chats back unless muted **(post)**.
- Holding chats in the list starts selection: green tick on the avatar, header
  becomes cross, count, pin, mute, archive, delete, overflow; pinned rows get
  drag handles and reorder live.
- Folders: hold the chats tab, or go through settings. A page offers ready-made
  ones (unread, personal) with an add button, or a new one: name, chats to
  include, chats to exclude. They become tabs with counts above the list; swipe
  sideways between them.
- **(post)** on Android, once folders exist the row swipe changes folder instead
  of archiving.
- **Back out:** cross in selection; cancel in the folder form.
- **Trips:** pulling down to find a hidden archive; a gesture that changes
  meaning.

## Undo and delete ★10

- **Deleting a chat** `[permissions 2019-01]` (iPhone): choosing delete opens a
  sheet with the chat's picture and name and three choices (clear history, delete,
  cancel). Then the row is gone and a bar counts down from 5 in a ring beside an
  Undo button. The bar covers the tabs while it runs. Undo opens the gap again and
  the row fades back in.
- **Deleting a message** `[calls 2023-12]`: the menu is replaced in place by
  "for both of us" (named) and "just for me", then the bubble crumbles into dust.
  No undo seen. Do not copy the dust: it costs battery and teaches nothing.
- **Deleting by date** `[devices 2021-12]`: pick start and end days (a band joins
  them), a red button, then the same countdown with the number of days and Undo.
  One-to-one chats only **(post)**.
- **(post `[unsend 2017-01]`)** unsending began with a 48-hour limit; the limit
  was later removed **(post, telegram.org/evolution)**.
- **Trips:** "for both of us" is the most consequential tap in the app and the
  two red rows look alike. Five seconds is short for a slow reader.

## Finding people and things

### Search `[filters 2020-09]` `[saved 2024-01]`

- Tap the search field: a row of frequent people, recent chats, and tabs (chats,
  media, links, files, music, voice). Results filter as you type.
- Typing a month offers date chips; choosing one puts a removable tag in the
  field.
- In a chat: **(post)** hold the title. The found word is highlighted; floating
  up and down arrows step through; a bottom bar holds calendar, sender filter,
  "12 of 54" and a switch to list view.
- **Back out:** Cancel.
- **Trips:** holding a title is undiscoverable. Offer a visible search button.

### Saved messages `[albums 2017-11]` `[saved 2024-01]`

- Your own chat, with a bookmark as its picture, near the top and first in the
  forward list. Each saved item has an arrow back to where it came from. Tapping
  the title switches to a view grouped by source chat.
- **Trips:** people do not guess they can write to themselves.

### Usernames, QR, invite links

- **Username** **(post `[usernames 2014-10]`)**: chosen in settings; lets others
  find you without your number.
- **QR** `[reactions 2021-12]`: a small code icon beside the username opens a
  full-screen card with picture, code and handle, colour choices and one share
  button. Back arrow leaves. Without username or visible number there is a
  temporary code **(post `[privacy 2022-12]`)**.
- **Invite links** `[autodelete 2021-02]` `[join 2021-11]`: group page, edit,
  invite links. Main link with copy and share and a count of who joined; extra
  links with sliders for lifetime and number of uses, and an approval switch.
  Each row's coloured icon drains and turns red when expired. With approval, a
  strip in the chat says how many are waiting; each gets add or dismiss.
- **Cannot be added to a group** `[speed 2023-03]`: a sheet names the people and
  offers to send them the link instead.
- **Trips:** links are long strings; our users would share the QR or the share
  button, never retype.

## Groups `[permissions 2019-01]` `[silent 2019-08]`

- Group page, pencil, Permissions (a row showing how many are on, like 8/8). A
  list of switches; off is red with a cross. A tick saves. Exceptions for single
  people below.
- Slow mode: a slider of steps from off to 1 hour. Members see the countdown
  inside the text box where they would type.
- **Back out:** back arrow. Whether leaving without the tick discards is not seen.
- **Trips:** an admin flips switches, presses back, and believes it saved. The
  countdown in the box is very clear.

## Space, data and self-destruction

### Storage `[storage 2022-12]`

- Settings, data, storage: a ring "calculating" first, then a ring chart with a
  total. Categories are checkboxes; unticking one updates the total and the big
  button, which always states the size it will free. Lower down: auto-remove
  periods by chat type with exceptions, a maximum size slider, and lists of
  chats, media and files by size. A line says everything can be downloaded again.
- **Trips:** "cache" means nothing. The reassurance is essential.

### Data saving `[unsend 2017-01]` `[translate 2023-02]` `[speed 2023-03]`

- Separate switches for mobile data, Wi-Fi and roaming, each with a one-line
  summary of what downloads and up to what size.
- A usage screen with tabs (all, mobile, Wi-Fi, roaming), totals by type, sent
  and received, since a stated date, with reset.
- **(post)** a power saving mode turns off animation and autoplay below a chosen
  battery level.
- **Trips:** the summaries are dense; "use less data" as one switch is easier.

### Auto-delete `[autodelete 2021-02]` `[privacy 2022-12]`

- Set per chat (off, a day, a week) or as a default for new chats (up to a month
  or custom). A notice confirms it in words; a centred line in the chat records
  who set it; avatars in the list get a small timer mark. A message's menu shows
  the time left.
- Only later messages are affected **(post)**.
- **Back out:** set to off.
- **Trips:** expecting old messages to go, or not expecting new ones to.

## Calls `[calls 2023-12]` (Android)

- Phone and video buttons in the profile header.
- Screen: large avatar, name, a status line (ringing, then signal bars and a
  timer); four labelled round buttons: speaker, video, mute, end (red). The whole
  background colour shows the state: blue while ringing, green connected, orange
  on a weak network, with words saying so; a line says when your mic is off.
- Four emoji at the top verify encryption; tap for the explanation.
- Video: you choose a camera before sharing; your picture sits in a corner; flip
  and stop video buttons.
- End: a duration and a star rating with a close button. A corner arrow shrinks
  the call without ending it **(inferred from the icon)**.
- **Trips:** colour alone would mean nothing; the written warnings carry it.

## Multiple devices `[devices 2021-12]`

- Settings, devices: a button to link a computer opens a camera scanner with the
  address to visit printed above. Below: this device, then others with app,
  place and last use, and one red row to end all others.
- Tap a device: details, whether it takes calls, end session. A setting ends
  sessions left idle for 1 week to 6 months.
- **Trips:** the listed town comes from the network address and can be wrong
  **(post `[join 2021-11]`)**, which frightens people.

## Themes and text size `[devices 2021-12]` (Android)

- Chat settings opens with a **text size slider** (default 16) over a live
  preview of two bubbles; below, a row of themes, a day or night row, and a full
  theme browser. Choices apply at once, no save.
- **Back out:** pick the old one again; no reset seen.
- **Trips:** none for the slider. Put text size first, as here. The theme builder
  is far more than our users need.

## Sources

All under `https://telegram.org/blog/`, fetched 2026-12-26.

| Tag | Post address | Published |
| --- | --- | --- |
| usernames | usernames-and-secret-chats-v2 | 2014-10 (date in text) |
| edit | edit | 2016-05 |
| instant-view | instant-view | 2016-11 |
| unsend | unsend-and-usage | 2017-01 |
| video-msg | video-messages-and-telescope | 2017-05 |
| albums | albums-saved-messages | 2017-11 |
| themes | themes-accounts | 2017-12 |
| 2x, mark | unread-replace-2x | 2018-06 |
| ios5 | telegram-5-ios | 2018-10 |
| permissions | permissions-groups-undo | 2019-01 |
| archive | archive-and-new-design | 2019-05 |
| silent | silent-messages-slow-mode | 2019-08 |
| options | scheduled-reminders-themes | 2019-09 |
| folders | folders | 2020-03 |
| filters | filters-anonymous-admins-comments | 2020-09 |
| pins | pinned-messages-locations-playlists | 2020-10 |
| autodelete | autodelete-inv2 | 2021-02 |
| voice-admin | voice-chats-on-steroids | 2021-03 |
| join | shared-media-scrolling-calendar-join-requests-and-more | 2021-11 |
| devices | protected-content-delete-by-date-and-more | 2021-12 |
| reactions | reactions-spoilers-translations | 2021-12 |
| reactions2 | video-stickers-better-reactions | 2022-01 |
| privacy | ultimate-privacy-topics-2-0 | 2022-12 |
| storage, hidden-media | hidden-media-zero-storage-profile-pics | 2022-12 |
| translate | profile-pics-emoji-translations | 2023-02 |
| speed | power-saving | 2023-03 |
| replies | reply-revolution | 2023-10 |
| calls | calls-and-bots | 2023-12 |
| saved | new-saved-messages-and-9-more | 2024-01 |
| trim | direct-to-channel-trim-voice-and-more | 2025-06 |

Also used: telegram.org/evolution (index) and telegram.org/faq.

## Not seen

Offline and failed-send states; the sending clock; what a member sees when a
permission blocks them; editing or cancelling a scheduled message; how to remove
a reaction; microphone or photo permission prompts; sound and vibration;
anything from the 2026 Android redesign; iPhone versions of Android-only clips
and the reverse.

## Corrections, 2026-12-26

The avatar moves with a swiped message; photos show no size before download; the
delete clip is an iPhone and its bar covers the tabs. Added: how an unheard voice
message looks. Sheets opened again: swipe to reply, archive swipe, selection,
voice lock, undo delete, photo download and the still pictures.
