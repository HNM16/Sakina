# Telegram: how it looks now

Checked 2026-12-26. Written from frames of Telegram's own blog videos and
pictures, not from the post text. Where a number comes from the Android source it
says so. Nobody ran the app. Corrected the same day by the senior after opening
the frames again; what changed is listed at the end.

## What the evidence is worth

| Tag | Source (`telegram.org/blog/…`) | What was looked at |
| --- | --- | --- |
| B1 | `crafting-android-design-and-more`, 9 Feb 2026 | Android redesign video (16 s), iOS video (8 s), bot button clip |
| B2 | `new-design-ai-summaries`, 3 Jan 2026 | iOS glass showcase, iOS summary video |
| B3 | `member-tags-disable-sharing-and-more`, 1 Mar 2026 | iOS videos |
| B4 | `ai-editor-mighty-polls-and-more`, 31 Mar 2026 | iOS poll video, one picture |
| B5 | `ai-bot-revolution-11-new-features`, 7 May 2026 | iOS sticker search and scheduling videos |
| B6 | `watch-apps-and-more`, 11 Jun 2026 | Watch video, one iOS picture |
| B7 | `communities-editor-invisible-messages`, 14 Jul 2026 | iOS editor and community videos |
| B8 | `welcome-messages-buttons-TG-13`, 25 Aug 2026 | iOS video, one picture |
| Src | `DrKLO/Telegram` master, app 13.4.6 (code 7421) | Named files and symbols |

- **Android rests on one promotional video** (B1). Everything from March on that
  we viewed is iOS. No Android message menu, media viewer, open search or
  person's profile was published in anything we viewed.
- The videos are staged: tilted phone mock-ups, a camera blur near the bottom
  edge, a drawn touch pointer, and "lens" reveals of bars. We treat those as film
  effects (inferred). The camera blur means **list frames cannot show how strong
  the app's own blur is**.
- The B2 and B1 pages also hold two videos inside HTML comments, so readers do not
  see them. One is an earlier Android preview, used below only where marked
  **[preview]**.
- The blog's newest post was 25 August 2026. Its June post says Android got new
  header bars; we saw no picture of them, so the Android headers here may be out
  of date.

## Bottom bar

Seen, Android (B1):
- A floating capsule, inset from the sides and bottom, narrower than the screen,
  nearly white, soft shadow.
- Four items, left to right: Chats, Contacts, Calls, Profile. Icon over label,
  labels always shown. Profile is the user's own picture. Chats carries a blue
  unread count.
- Selected: filled icon and label in the accent, on a pale accent capsule.
  Others: outline icon, dark label.
- The third slot here is Calls. The source says Settings sits there unless the
  Calls tab is turned on (see `features-visual.md`).
- **[preview]** had another order: Contacts, Calls, Chats, Profile. It did not
  ship that way in B1.

Seen, iOS (B2): a capsule with Contacts, Calls, Chats, Settings, and a separate
round search button to its right. This is from an abstract showcase.

Numbers (Src): 56 dp high, 8 dp margin, capsule radius half the height, maximum
width about 328 dp (`DialogsActivity.MAIN_TABS_HEIGHT`, `MAIN_TABS_MARGIN`,
`MainTabsActivity`).

Scrolling: no clip shows the bar during a real scroll. In the chat list the
source hides it only while searching or while a preview covers the screen
(`DialogsActivity.checkUi_mainTabsVisible`), so it appears to stay put when
scrolling (inferred). Hiding is a 40 dp drop with a fade over 380 ms, fast then
slow (`MainTabsActivity.animatorTabsVisible`, `checkUi_tabsPosition`).

- **Switcher expects:** four labelled tabs at the bottom, Chats first and default,
  unread count on it, filled accent icon for where you are.
- **Skip:** the floating capsule and what shows through it. A docked solid bar
  does the same work and costs nothing to draw.

## Chat list rows

Seen (B1 Android, B7 iOS):
- Round picture, bold name, one grey preview line (in a group, the sender's name
  first), time at top right, unread badge under it. Two ticks in green left of
  the time on your last message. Mute is a small grey mark after the name. A pin
  sits with the time inside one grey capsule on Android, and in the unread
  badge's place on iOS.
- The unread badge is in the accent, grey when the chat is muted.
- Online is a green dot on the picture. A segmented ring means a story; a red
  "live" label hangs under a picture that is streaming.
- Flat white, no cards. We could see no dividers on Android; iOS has faint inset
  hairlines (at video resolution).
- Saved Messages and contacts without photos are a colour disc with an icon or
  initial. **Ordinary groups and channels are round.** Communities (B7) are
  rounded squares, and so are groups that have topics switched on: a corner of 16
  on a 52 picture on Android, a quarter of the size on iOS (Src
  `DialogCell.avatarRadius`; iOS `ChatListItem.avatarClipStyle`).
- The compose button is in no frame. The source draws one at bottom right, above
  the bar, and hides it while the list scrolls down (Src `floatingButton3`,
  `hideFloatingButton`). It opens the people list.

- **Switcher expects:** this exact reading order, ticks before the time, grey
  badge for muted.
- **Skip:** story rings, emoji beside names, animated status icons.
- Note for `DIRECTION.md` decision 1: on Telegram a rounded square already means
  "a group with rooms inside". Ours will mean "any group". Harmless, but nobody
  arrives knowing it, so the member count must say it too.

## Contacts and Calls

Seen, Android (B1; the calls page also in the **[preview]**):
- Contacts: picture, name, one status line, blue when online, grey "last seen"
  otherwise. No other controls in the row.
- Calls: picture, name, then a small arrow and the date and time. Arrow up-right
  for a call you made, down-left for one you got, red when you missed it. At the
  right a phone or camera button. In the preview: a title, a search field and a
  "new call" row at the top.
- A call also leaves a bubble in the chat: kind of call, time, length, and a phone
  button (B3, iOS).
- **Tapping the row opens the chat; only the phone button calls** (Src
  `CallLogActivity.onClick`, `onCallClick`).

- **Switcher expects:** the call button at the right, and a row that is safe to
  touch.
- **Skip:** group calls and "join" buttons.

## Headers and search

Seen, Android (B1):
- Chats: app name in accent at the top, small overlapped story pictures beside
  it, one overflow menu. Under it a grey full-width search pill, then folder tabs
  in one white capsule with a soft shadow: each with a count, the selected one on
  a pale accent capsule.
- Pulling the list opens the story pictures into a labelled row between title and
  search.
- Settings: back, search, overflow over the large picture; once scrolled, a plain
  bar with the title at the left and a hairline.
- **[preview]** conversation: back, picture, name with status under it, call,
  overflow, on a solid pale bar.

Seen, iOS (B7, B8): chats header is a text button left, centred title, two icon
buttons right. A conversation has three separate floating pieces: round back
button (no unread count in any 2026 frame we opened; clips from 2018 show one),
centred name capsule with status, picture at right. A pinned message is a fourth
capsule below.

Search: on Android it is a visible field, not an icon; opening it was never
shown. In the B2 showcase the iOS search button stretches into a field at the
**bottom**, with a row of category segments above it (chats, channels, apps,
posts, media).

- **Switcher expects:** a search field visible at the top of the list on Android;
  name and last seen in the conversation header, tappable for the profile.
- **Skip:** the split floating header, bottom-anchored search, story row.

## Conversation and composer

Seen:
- Android dark (B1): one dark rounded field holding the emoji button, the text
  and the clip, then a separate round accent button at the right that switches
  between microphone and camera.
- iOS (B2, B3, B8): three pieces: round clip button, text capsule with a sticker
  or schedule icon at its right end, round microphone. With text, the microphone
  becomes a round send button. In a channel the reader gets a single mute or
  unmute capsule with a round button on each side.
- With a long draft an expand button and an AI button appear (B7). The expanded
  editor is a full-height sheet with close, undo and redo at the top and a
  formatting toolbar at the bottom.

- **Switcher expects:** clip and emoji at the field, one round button that is mic
  when empty and send when not, hold to record.
- **Skip:** the camera-message toggle on the same button (easy to hit by
  mistake), AI button, rich editor.

## Bubbles

Seen: large round corners with a small tail on the lower sender-side corner;
time inside at bottom right, ticks beside it; reactions as small pills inside the
bubble; date as a translucent capsule in the middle; group messages show a
coloured sender name and a small picture at the foot; a quoted reply is a tinted
block with a side bar. Voice: round play button, waveform, length, transcribe
button. Scroll-to-bottom is a round button with a count **[preview]**. Incoming
white and outgoing pale green on a patterned gradient wallpaper (light); dark
grey and purple on near-black (the B1 dark theme). Both are the shipped defaults,
not staging: see the colour tables in `measurements.md`. Default corner radius
17 dp, user-adjustable (Src `SharedConfig.bubbleRadius`).

- **Switcher expects:** own messages right and tinted, time and ticks inside,
  date chips, swipe to reply, reactions under the text.
- **Skip:** gradient and doodle wallpapers, tail curves drawn as custom paths if
  a corner does the job.

## Menus

Seen, iOS only (B1, B2, B3): a rounded translucent panel, icon left of each
label, destructive item in red, "select" set apart below a line. For a message
the whole conversation blurs behind and the pressed item stays sharp. From a
profile's "more" button the menu grows out of that button. Where an action is
forbidden the item is removed and a sentence in the menu says why.

Android: **not seen.** Only the closed overflow dots appear.

- **Switcher expects:** a short menu at the message: reply, copy, forward, edit,
  delete, select; delete in red.
- **Skip:** background blur (dim instead), liquid growth from the button.

## Sheets and dialogs

Seen:
- Android attach sheet (B1, dark): drag handle, rounded top, three-column photo
  grid with a camera tile and a selection circle per photo. A floating capsule of
  five tabs at the bottom (gallery, file, location, poll, contact). File tab: a
  few source rows with round coloured icons and a line of explanation, then
  recent files with sizes. Location tab: a map, then a row for sending the spot.
- iOS (B3, B5, B8): sheet with rounded top, close button top left, title centred,
  one full-width accent button at the bottom. A full-height sheet leaves the
  previous page peeking above it, shrunk and dimmed.
- iOS alert (B2): small centred rounded card, two stacked capsule buttons.

- **Switcher expects:** clip opens a sheet with recent photos at once and other
  types one tap away; file sizes shown.
- **Skip:** the translucent floating tab capsule inside the sheet.

## Profile

Seen:
- Own, Android (B1): a solid colour header (the user's chosen colour, faint
  repeated emoji pattern, slight lightening behind the picture), large round
  picture, name, status; three equal tiles (set photo, edit, settings); a music
  line; a white card of number, username and bio with a grey caption under each;
  a segmented strip of tabs.
- Person, iOS (B3): picture, name, last seen, four tiles (call, mute, search,
  more), info card, then a tab strip that starts with posts and gifts, with media
  and files after them.
- Group, iOS (B7, B8): the same with three tiles (mute, search, more) and tabs
  members, media, files, voice, links. An admin gets one "group settings" row
  above the tabs. Inside it, each row shows its **present value** at the right:
  a count, "all", "off", "visible".

- **Switcher expects:** tap the name in a chat, get picture, a row of actions,
  then shared media in tabs.
- **Skip:** patterned colour headers, music on profile, gift tabs.

## Settings

Seen, Android (B1): grey ground; centred picture with a small camera badge, name,
number and username; rows in white rounded cards. Each row: a coloured
rounded-square icon, title, one grey line saying what is inside. No chevrons, no
dividers visible. Account, chat settings, privacy and security, notifications,
data and storage, folders, power saving, language; then a second card of paid
items with balances.

Seen, iOS (B8): same cards and coloured icons, one line per row with a chevron,
under a colour profile header. **The order differs**: saved messages, recent
calls, devices, folders; then notifications, privacy, data and storage,
appearance, power saving, language. Section labels in small capitals on form
screens (B4, B6).

- **Switcher expects:** one scrollable list and a line saying what is inside.
  There is no single order to copy, because the two apps disagree.
- **Skip:** the paid block, and the icon tiles (see below).

## Media viewer

Seen, iOS only (B1): black full screen; back at top left, name and date in a
centre capsule, more at top right; over the video three translucent circles (back
15 s, pause, forward 15 s); a scrubber capsule with elapsed and remaining; at the
bottom share at left, a grouped capsule (picture in picture, settings, full
screen) and delete at right. Closing shrinks the video back into its bubble.

Android: **not seen.**

- **Switcher expects:** tap to open full screen, sender and date on top, share and
  delete reachable, swipe or back to close.
- **Skip:** translucent button clusters; plain solid scrims are enough.

## Android against iOS

| | Android (B1) | iOS (B2, B3, B8) |
| --- | --- | --- |
| Translucency | Floating bars, composer and sheet tabs; system effects can be turned down under Power Saving (B1 text) | Everywhere: headers, buttons, bars, menus, alerts, with refraction |
| Corners | Capsules for bars and search; large card corners | Capsules and circles even for single header buttons |
| Colour | White or near-black ground, one blue accent; colour in pictures, icon tiles and profile headers | Same, over tinted wallpapers showing through the glass |
| Depth | Soft shadow under floating pieces; flat lists | Layers told apart by glass and blur; page shrinks behind sheets |

## Transitions

Sampled every 40 ms from the published videos, so lengths are approximate (give
or take 80 ms) and assume the video plays at real speed.

| Transition | Shape | About | Source |
| --- | --- | --- | --- |
| Android: story row opens | Follows the pull, then snaps; overlapped pictures spread into a row, soft mid-way, names appear last | 250 to 300 ms snap | B1 |
| Android: change tab | Pages slide sideways, selected capsule moves with them, strong slow-down; the new icon fills slightly later | 200 to 240 ms | B1 |
| Android: profile tile to Settings | The tapped tile grows into the new page, old page dims, content sharpens | 320 ms | B1 |
| Android: mic to camera button | Glyph reshapes into the other, button swells a little and settles | 200 ms glyph, 400 ms with settle | B1 |
| Android: attach sheet tab | Highlight moves to the tab, content cross-fades | 160 ms highlight, 350 ms content | B1 |
| Android: bar hide and show | 40 dp drop with fade, fast then slow | 380 ms | Src |
| iOS: push a page | New page from the right with rounded leading corners, old page dims | 360 ms | B8 |
| iOS: full sheet | Rises from the bottom, page behind shrinks into a dimmed card | 280 to 320 ms | B8 |
| iOS: menu from a button | Grows out of the button, labels bend then settle | 360 to 400 ms | B3 |
| iOS: message menu | Background blurs at once, menu grows from a small shape | 400 ms | B3 |

- **Switcher expects:** tabs that slide, pages that come from the side, sheets
  from the bottom, everything finished well under half a second.
- **Skip:** morphs, bending text, blur during movement, anything that needs the
  screen redrawn through a shader. Our own `MOTION.md` still decides what may
  move.

## Where following Telegram would break our direction

| Telegram does | `DIRECTION.md` | Do we lose anything? |
| --- | --- | --- |
| Floating capsule bar | Banned by name | Little. Today's Telegram looks different from ours, but order, labels and selected state carry the habit. Keep them; dock the bar. |
| Glass headers, composer, menus, viewer | Glass and blur banned | On Android, almost nothing. On iOS we will look like an older app to some. Solid surfaces also read better in direct sun (our judgement, not tested). |
| Blur behind message menu | Banned | Nothing, if a flat dim does the same job and the pressed bubble stays bright. |
| Blur inside transitions | Banned | Only polish: it hides the join in a morph. Without morphs there is no join to hide. |
| Gradient wallpapers and profile headers | Gradients banned | A way to make a chat feel personal. No task gets harder. |
| Coloured icon tile on every settings row | Banned (tinted icon beside every row) | **Yes, something.** Colour lets people find a row without reading it, which matters for slow or second-language readers. Plain icons, short lists and clear subtitles only partly make up for it. Worth testing with the four people we design for. |
| Small capital section labels (iOS) | Banned | Nothing. |

## Not seen

- Android: message menu, selection, media viewer, open search, another person's
  profile, group creation, the June header bars, any real scroll.
- Both: swipe actions on rows, voice recording, offline and failed states, large
  text, Tajik or Russian text, any behaviour on a cheap phone.
- Videos not sampled: B4 editor and two later clips, most B5 clips, B7 third
  clip, B8 second clip.
- Posts older than late December 2025 were left out.

## Corrections, 2026-12-26

Groups with topics are rounded squares too; where the pin sits; the back button's
count; person and group profiles told apart; settings order differs on iOS.
Added: Contacts and Calls, the compose button. Frames opened again: the Android
redesign, bar, attach sheet and settings; the hidden Android preview; iOS B2, B3,
B7 and both B8 clips.
