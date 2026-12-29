# Measurements from Telegram's open-source clients

Facts and numbers only. Read on 2026-12-26 from each `master` branch (the commit
hash and date were not available; the versions below come from files in the tree).

| Key | Source | Version and where it says so |
| --- | --- | --- |
| Android | `DrKLO/Telegram`, under `TMessagesProj/src/main/` | 13.4.6 (7421), `gradle.properties` |
| iOS | `TelegramMessenger/Telegram-iOS`, under `submodules/` | 13.5, `versions.json` |
| Web | `Ajaxy/telegram-tt` (Web A), under `src/` | 13.0.7, `public/version.txt` |
| Sakina | `apps/mobile/lib/src/` in this repo | working tree |

Units: Android dp (text set in dp), iOS pt, Web CSS px (1rem = 16px), Flutter
logical px. Default settings, phone portrait. **inf.** = inferred or calculated
from several values, not written as one number anywhere. **n/r** = not found in
the files read. Nothing here was run or watched on a device.

Corrected the same day by the senior, who re-read about thirty of these values in
the source. Changed values are marked **(c)** and listed at the end. "Sakina now"
is the shipping app; the new kit (`docs/design/app/kit/`) already fixes several of
these.

## Files and symbols cited

| Tag | File | Symbol |
| --- | --- | --- |
| A-DC | `java/org/telegram/ui/Cells/DialogCell.java` | `heightDefault`, `onMeasure`, `buildLayout`, `BADGE_*`, `onDraw` |
| A-CMC | `.../ui/Cells/ChatMessageCell.java` | `setMessageObject`, `drawBackgroundInternal`-area layout, `getExtraTextX` |
| A-MO | `.../messenger/MessageObject.java` | `getMaxMessageTextWidth` |
| A-MD | `.../ui/ActionBar/MessageDrawable.java` | `draw`, `generatePath` |
| A-TH | `.../ui/ActionBar/Theme.java`, `ThemeColors.java` | paint setup, `createColors` |
| A-SC | `.../messenger/SharedConfig.java` | `fontSize`, `bubbleRadius` |
| A-AT | `assets/bluebubbles.attheme` (default day, "Blue"), `assets/darkblue.attheme` (default night, "Dark Blue") | |
| A-AB | `.../ui/ActionBar/ActionBar.java`, `ui/Components/ChatAvatarContainer.java` | `getCurrentActionBarHeight`, `avatarSizeInDp`, `setGlassMode` |
| A-ABL | `.../ui/ActionBar/ActionBarLayout.java` | open animation, swipe back |
| A-EV | `.../ui/Components/ChatActivityEnterView.java` | `DEFAULT_HEIGHT`, `messageEditText` |
| A-CA | `.../ui/ChatActivity.java` | reply swipe, grouping (`pinnedTop`, `pinnedBottom`) |
| A-AD | `.../ui/Components/AvatarDrawable.java` | `getColorIndex`, `setInfo` |
| i-CLI | `ChatListUI/Sources/Node/ChatListItem.swift` | `ChatListItemNode` layout |
| i-CON | `TelegramUI/Components/Chat/ChatMessageItemCommon/Sources/ChatMessageItemCommon.swift` | layout constants, `chatMessagePeerIdColors` |
| i-BUB | `TelegramUI/Components/Chat/ChatMessageBubbleItemNode/Sources/ChatMessageBubbleItemNode.swift` | layout, `swipeToReplyGesture` |
| i-IMG | `TelegramPresentationData/Sources/ChatMessageBubbleImages.swift` | `messageBubbleImage`, `messageBubbleArguments` |
| i-SET | `TelegramUIPreferences/Sources/PresentationThemeSettings.swift` | `PresentationChatBubbleSettings.default` |
| i-DAY, i-DARK | `TelegramPresentationData/Sources/DefaultDayPresentationTheme.swift`, `DefaultDarkPresentationTheme.swift` | |
| i-AV | `AvatarNode/Sources/AvatarNode.swift`, `PeerAvatar.swift` | |
| i-DS | `TelegramUI/Components/Chat/ChatMessageDateAndStatusNode/Sources/ChatMessageDateAndStatusNode.swift` | |
| i-CG, i-NAV, i-NTC | `Display/Source/ContextGesture.swift`, `Navigation/NavigationContainer.swift`, `Navigation/NavigationTransitionCoordinator.swift` | |
| i-TI | `TelegramUI/Components/Chat/ChatTextInputPanelNode/Sources/ChatTextInputPanelNode.swift` | |
| W-* | `components/left/main/Chat.scss`, `Chat.tsx`, `ChatBadge.module.scss`; `components/ui/ListItem.scss`; `components/common/Avatar.tsx`, `Composer.scss`; `components/middle/MiddleHeader.scss`; `components/middle/message/Message.scss`, `_message-content.scss`, `hooks/useOuterHandlers.ts`; `components/middle/helpers/groupMessages.ts`; `styles/_variables.scss`, `themes.json`; `util/captureEvents.ts`; `hooks/useContextMenuHandlers.ts`; `global/helpers/chats.ts`; `config.ts` | |

## Chat list

| Item | Android | iOS | Web | Sakina now | Remark |
| --- | --- | --- | --- | --- | --- |
| Row height | 70 + 1 divider; three-line setting 76 (A-DC) | from line heights: 8+8+1-21 + title + 3 preview lines - 4; not computed (i-CLI) | 72 = 54 avatar + 9+9 (inf., W ListItem.scss) | ~64 (inf. from Flutter `ListTile`, `chat_list_screen.dart`) | Ours is tight for two lines |
| Avatar | 52; three-line 56 (A-DC) | 60 max, scales with font (i-CLI) | 54 (`AVATAR_SIZES.large`) | 48; 40 under 375 wide (`layout.avatarSize`) | Worse: a 360 phone gets 40 |
| Picture shape **(c)** | round; groups with topics corner 16 of 52; communities corner 12 (A-DC, `avatarRadius`) | round; groups with topics corner 25% of size (i-CLI `avatarClipStyle`, i-AV) | n/r | round for all | DIRECTION: rooms 30%. On Telegram that shape means "a group with rooms inside" |
| Avatar left / text left | 11 / 76; three-line 78 (A-DC) | 16 / 24+avatar = 84 (i-CLI) | button padding 9, gap 8 | 16 / 16+48+16 = 80; narrow 12 / ~68 | |
| Name | 17 bold, 16 for the second paint set (A-DC) | 16 semibold | 16 semibold (W ListItem.scss) | 16 regular (Material default, inf.) | Worse: name does not lead |
| Preview | 16 (15 second set), 1 line default | 15 regular, up to 2 lines | 16, 1 line | 12 `bodySmall`, 1 line | Worse: 12 is too small in sun |
| Time | 12 (A-TH) | 14 | n/r | none shown | Worse |
| Vertical positions | avatar top 9, name 31 (paint baseline area), preview 39, time 16, badge 38 (A-DC) | centred avatar | flex | Material default | |
| Unread badge | height 20.67, side padding 6.33, min text 8, right margin 15.67; text 13 bold (A-DC, A-TH) | diameter 20, text 12 semibold tabular (i-CLI) | min 22 x 22, padding 7, radius 12, text 14 medium | min 20 x 20, padding 6 (`indicators.dart`) | Comparable |
| Online dot | 10 with 2 ring (radius 5 on 7) (A-DC) | image, size n/r | n/r | none seen in list | |
| Divider | 1, inset to text column | from text column | none (rounded hover rows) | none | Fine (brand: space) |

## Bubbles

| Item | Android | iOS | Web | Sakina now | Remark |
| --- | --- | --- | --- | --- | --- |
| Corner radius | 17, user-adjustable (A-SC) | 16 (i-SET) | 15 (`--border-radius-messages`) | 16 (`chat_screen.dart`); DIRECTION says 18 | |
| Grouped corner (sender side) | 6 = min(6, radius) (A-MD) | 8 (i-SET, `auxiliaryRadius`) | 6 | none | Worse: no grouping shape |
| Tail | only on last of a group; bottom, sender side; body inset 8 for it (A-MD); grouped ones use the no-tail drawable (A-CMC) | only when no neighbour below; tail art 23 x 21 (i-IMG) | SVG appendix on last in group; its corner radius 0 | no tail | Sender side is carried by alignment and colour only |
| Max width | text ≤ screen − 80; incoming in group with avatar − 52 more (A-MO). Bubble ≈ text + 31; ≈ 300 of 360 (inf.) | phone set (`compact`): screen − 36 up to 500 wide, then 85%; wide set 65% (i-CON). Content then minus ~15, and avatar 38 in groups | 464 (29rem), own 480. On windows ≤ 600 wide **(c)**: screen − 60, or − 100 where pictures show, so 300 or 260 of 360 (W `_message-content.scss`) | 78% of (pane − gutters); 86% under 375 (`bubbleMaxWidth`): 289 at 360, 279 at 390 | Ours is narrower than all three: 289 against about 300 at 360, 279 against about 330 at 390. Tajik wraps sooner |
| Inner padding | ~11 sides (inf.); text + 19.5 = height (A-CMC) | top 6.3, bottom 5.7, sides 11 (i-CON `compact`; 10 in the wide set) | 5 top, 8 sides, 6 bottom | 12 sides, 8 top and bottom | Comparable, ours a bit looser |
| Edge of screen to bubble body | ~11 (tail reaches ~5) (inf.) | 3 + 6 tail inset (i-CON) | n/r | 16 (12 narrow) | Ours gives away width |
| Gap inside a group | ~2 (inf. from `offsetBottom`, drawable padding 2) | 0 merged spacing (i-CON) | 6 | 6 always | Worse: no rhythm |
| Gap between groups | ~6 (inf.) | 2 + 1 px (i-CON `defaultSpacing`) | 10; 7 at ≤600 wide | 6 always | |
| What groups | same sender, ≤ 5 min (A-CA) | n/r | same sender, ≤ 10 min (`GROUP_INTERVAL_SECONDS`) | nothing | Add grouping |
| Media corner | follows bubble radius | 15 / 7 phone, 16 / 8 wide (i-CON) | follows bubble | 10 | |

## Text in a conversation

| Item | Android | iOS | Web | Sakina now | Remark |
| --- | --- | --- | --- | --- | --- |
| Message text | 16; 18 on tablets (A-SC) | 17 base (inf. from scale `n/17`) | 16; iOS 17, macOS 15 (`config.ts`); line-height 1.31 | 14 (`bodyMedium` by default, inf.) | Worse, and against DIRECTION's 16 |
| Sender name / reply | (2 × size + 10)/3 = 14, bold name (A-TH) | n/r | size − 2 = 14 | 12 `bodySmall` area | |
| Time | 12 (A-TH) | 11 (i-DS) | 12 (0.75rem) | 11 `labelSmall`, tabular | |
| Ticks | two drawables offset 5.5 | 11 (i-DS `checkSize`) | icon | 14 Material icon | We have no "read" state drawn |
| How time tucks in | reserve = time width + 6. If last line + reserve fits under the max, the bubble widens to hold it; otherwise time takes its own line. Time sits 6.5–7.5 above the cell bottom (A-CMC) | status node is given the last line's trailing width and returns a size that fits beside or below it (`ChatMessageTextBubbleContentNode`, i-DS) | meta placed bottom-right inside the text flow (W `_message-content.scss`, `MessageMeta.scss`) | inline `WidgetSpan`, 8 gap, wraps when full | Same idea; ours is fine |
| Date / service text | max(16, size) − 2 = 14 bold (A-TH) | n/r | n/r | 12 muted | |

## Header and composer

| Item | Android | iOS | Web | Sakina now | Remark |
| --- | --- | --- | --- | --- | --- |
| Header height | 56; landscape 48 (A-AB) | n/r (UIKit default is 44: inf.) | 48 (`--middle-header-height`), floating, radius 32 | 56 (Flutter default) | Same as Android |
| Header title / subtitle | 17.5 / 13.5 in a chat **(c)** (`setGlassMode`, always on there); 20 alone (A-AB) | n/r | 17–18, line 24 (W MiddleHeader.scss) | 17 w600 / 12 | Subtitle small |
| Header avatar | 42 (A-AB) | 37–40 n/r exactly | n/r | 34 | Smaller than Telegram |
| Composer field | height 44, text 18, padding 9/10, grows to 6 lines (A-EV) | field min ~33–35, panel ≈ field + 14; grows to max 12 lines by space (i-TI) | radius 15; height var n/r | ~40, text 16 (inf.), 4 lines, outlined box | 4 lines is short |
| Composer buttons | 44 x 44 (emoji, attach, mic/send) (A-EV) | 40 x 40 (i-TI) | main button variable, n/r | 48 x 48 send | Ours is better (tap area) |

## Tap areas

| Item | Android | iOS | Web | Sakina now |
| --- | --- | --- | --- | --- |
| Smallest control seen | 44 composer buttons | 40 composer buttons | n/r | 44 floor, 48 used (`minTapTarget`, `tapTarget`) |

Sakina is as good or better here. Keep 48.

## Gestures

| Item | Android | iOS | Web | Sakina now | Remark |
| --- | --- | --- | --- | --- | --- |
| Reply swipe direction | **leftward** (A-CA) | **leftward**; both-directions flag is off (i-BUB) | **leftward** (W `useOuterHandlers.ts`) | **rightward**, toward the end (`swipe_to_reply.dart`) | Worse: against what users' thumbs know, and it shares a direction with swipe-back |
| Reply threshold | 50; travel capped at 80 (A-CA) | 45 on their message, 60 on yours **(c)** (i-BUB) | 20 to register direction (`SWIPE_THRESHOLD_DEFAULT`), acts on release | 56 (`SwipeToReply.threshold`) | |
| Past threshold | hard stop at 80 | rubber band from the threshold, range 100, coefficient 0.4, so never past 145 or 160 **(c)** | n/r | 0.28 resistance | |
| Haptic | once on crossing 50; again if you go back and cross again | heavy impact on crossing | n/r | selection click on crossing | Same idea |
| Start condition | ≥ 0.4 cm and \|dx\|/3 > dy | recognizer, n/r | 10 px, tolerance 1.5 | Flutter drag slop; 20 edge strip excluded | |
| Back swipe | starts anywhere on the page after 0.4 cm, \|dx\|/3 > dy; completes past width/3 or fling ≥ 3500 px/s (A-ABL). With the system's own back gesture **(c)** the page moves at most 280, needs 28, and settles in 320 to 380 ms, quint out | edge/anywhere recognizer; finish decided by a velocity tracker, threshold n/r (i-NAV) | edge 20 reserved on iOS (`IOS_SCREEN_EDGE_THRESHOLD`) | Cupertino edge strip 20 | Android users lose swipe-from-anywhere |
| Long press | system timeout (`getLongPressTimeout`, normally 400 ms, inf.) | 120 ms delay + 200 ms squeeze ≈ 320 ms (i-CG); ignored within 8 of the left edge | 400 ms (`LONG_TAP_DURATION_MS`) | Flutter default 500 ms (inf.) | Ours is the slowest |

## Motion

| Item | Android | iOS | Web | Sakina now | Remark |
| --- | --- | --- | --- | --- | --- |
| Open a page | 150 ms; slides 48 and fades; decelerate 1.5 (A-ABL) | full-width slide, page under moves 0.3 of width, dim up to 0.1; spring, 0.5 s in navigation updates (i-NTC, i-NAV) | 300 ms cubic(0.33,1,0.68,1); slide 300 ms cubic(0.25,1,0.5,1); longer variants under other selectors | 320 ms (`SakinaMotion.long`), Cupertino full slide, third parallax | Note: Android does **not** do a full-width slide on open, contrary to the comment in `motion.dart` |
| Release after back swipe | complete: 200 ms × distance fraction, min 50; cancel: 320 ms × fraction, min 120 (A-ABL) | spring | as above | Flutter's | |
| Named curves | quint out (0.23,1,0.32,1); ease out (0,0,0.58,1); standard (0.25,0.1,0.25,1) (`CubicBezierInterpolator.java`) | springs; context press 200 ms (i-CG) | as above; select 200 ms ease-out | quick 120, base 180, travel 260, long 320; easeOutCubic | Ours is in range |
| Context menu open | n/r | 200 ms after the 120 ms hold (i-CG) | n/r | 260 (`travel`) | |

## Avatar colour without a photo

| Item | Android | iOS | Web | Sakina now |
| --- | --- | --- | --- | --- |
| Rule | \|id mod 7\| (A-AD `getColorIndex`) | \|id\| mod palette count (i-AV); count 7 inf. | chosen peer colour, else id mod 7 (`getPeerColorKey`) | none: one grey (`palette.line`) |
| Fill | two-colour gradient | two-colour gradient | gradient from white at −300% to the colour | flat |
| Text | first letter of first name + of last name's last word; 18 bold default | rounded bold | 2 letters, size/2 − 4 | one letter, size × 0.4, w600 |

Android pairs, top / bottom (`ThemeColors.java`), in index order:

| 0 red | 1 orange | 2 violet | 3 green | 4 cyan | 5 blue | 6 pink |
| --- | --- | --- | --- | --- | --- | --- |
| #FF845E / #D45246 | #FEBB5B / #F68136 | #B694F9 / #6C61DF | #9AD164 / #46BA43 | #5BCBE3 / #359AD4 | #5CAFFA / #408ACF | #FF8AAC / #D95574 |

iOS name colours in chats, 7 (i-CON): #FC5C51 #FA790F #895DD5 #0FB297 #00C0C2 #3CA5EC #3D72ED.

Sakina is clearly worse: a list of identical grey circles. DIRECTION's six glazes
with a stable id rule is the same mechanism. Telegram draws white initials; check
each glaze for at least 3:1 with its initial colour.

## Colours and contrast

Ratios are WCAG 2.x, computed here with any alpha blended over the fill. Wallpaper
behind bubbles is ignored. Accent recolouring by the user is not covered.

### Day

| Pair | Android (A-AT "Blue", `ThemeColors.java`) | iOS classic (i-DAY) | Web (`_variables.scss`, `themes.json`) | Sakina (`theme.dart`) |
| --- | --- | --- | --- | --- |
| Incoming fill / text | #FFFFFF / #000000, 21.0 | #FFFFFF / #000000, 21.0 | #FFFFFF / #000000, 21.0 | #FFFFFF / #0C1524, 18.3 |
| Incoming time | #A1AAB3, 2.4 | #525252 at 60%, 2.9 | #686C72, 5.3 | time uses full text colour, 18.3 (muted would be 5.3) |
| Own fill / text | **(c)** #EFFFDE / #000000, 20.0 | #E1FFC7 / #000000, 19.3 | #E1FFC7 / #000000, 19.3 | #D2EEE9 / #0C1524, 14.9 |
| Own time | **(c)** #70B15C, 2.5 | #008C09 at 80%, 3.0 | #4FAE4E, 2.6 | 14.9 (muted 4.4) |
| List name / preview | #1A1D21 16.9 / #75787A 4.5 | #000000 21.0 / #8E8E93 3.3 | #000000 21.0 / #707579 4.7 | #0C1524 17.0 / #5A6C88 5.0 (on ground) |
| Badge | white on #229AF0, 3.0; muted #BEC3C7 | white on #0088FF, 3.5; muted #B6B6BB | white on #3390EC, 3.3 | white on #127D87, 4.9 |

### Night

| Pair | Android (A-AT "Dark Blue") | iOS "Dark" (i-DARK) | Web dark (`themes.json`) | Sakina |
| --- | --- | --- | --- | --- |
| Ground | list #1D2733, chat #151E27 | black family | #212121, secondary #0F0F0F | #0A1220 |
| Incoming fill / text | #232E3B / #FAFAFA, 13.2 | #1D1D1D / #FFFFFF, 16.9 | #212121 / #FFFFFF, 16.1 | #18243A / #E7EDF7, 13.2 |
| Incoming time | #8091A0 at 85%, 3.5 | white 50%, 5.2 | #AAAAAA, 6.9 | 13.2 (muted 5.2) |
| Own fill / text | **(c)** gradient #258DE5, #4272DF, #8146D7, #9F3EAA / white, 3.5 to 5.6 | gradient #61BCF9 to #0088FF / white, 2.1 to 3.5 | #766AC8 / #FFFFFF, 4.5 | #14504A / #E7EDF7, 7.8 |
| Own time | **(c)** white, 3.5 to 5.6 | white 50%, 1.5 to 1.9 | white 53%, 2.4 | 7.8 (muted 3.1: never use muted here) |
| List name / preview | #E9EEF4 13.0 / #7D8B99 4.3 | n/r | #FFFFFF 16.1 / #AAAAAA 6.9 | #E7EDF7 15.9 / #8496B3 6.2 |

iOS also ships a tinted night theme whose colours are derived from accent #2EA6FF
(`DefaultDarkTintedPresentationTheme.swift`); not computed.

**Why the Android own bubble changed.** The first pass read #E6F2FC and #3E618A
from the theme files. The app does not show those by default: the day theme starts
on a built-in accent that takes its colours from `ThemeColors.java` instead
(`Theme.getColorFromTable`, `isDefaultMyMessagesBubbles`), and the night theme
starts on one that paints a four-colour gradient (`setAccentColorOptions`,
`isHome`). The published videos show the same: pale green by day, purple by night.
So by day Telegram on Android, iPhone and the web, and WhatsApp (general
familiarity), all paint your own message green. Ours is the only turquoise one.

Fill against ground, Sakina: own 2.0 night and 1.14 day; theirs 1.21 night and
1.07 day. Theirs has a 1 px border in both themes; DIRECTION allows one only in day.

Telegram's time stamps often fall below 3:1. Do not copy that. Ours pass, but a
quieter time (day muted on either bubble, night muted on incoming only) would read
better and still pass 4.3.

## Where Sakina differs most, in order

1. No avatar colour (one grey).
2. Message text 14, preview 12: smaller than all three clients.
3. No time in the chat list.
4. No grouping: same 6 gap and same four corners for every bubble.
5. Reply swipe goes the opposite way to all three.
6. Long press 500 ms against 320–400.
7. Avatar 40 on a 360 phone, because 360 counts as narrow (`narrowWidth` 375).

## Not seen

iOS header height, row height in points, grouping interval, swipe-back threshold,
avatar gradient values. Web avatar gradient values (they come with peer colours),
composer height. Android compact and "glass" layout variants, tablet layouts and
forum rows were skipped. Android theme values are the asset defaults; a signed-in
account may show other accents. Whether the Android search field scrolls away with
the list was not settled from the source.

## Corrections, 2026-12-26

1. Android own bubble, day: fill and time. 2. Android own bubble, night: fill and
time. 3. Android chat header text sizes. 4. iPhone reply distance and travel.
5. Web bubble width on a phone, now traced. 6. Picture shape, added. 7. Android
back with the system gesture, added. Checked and unchanged: row 70 and 76, avatar
52 and 11 from the edge, name 17, preview 16, time 12, badge, online dot, header 56
and 48, header picture 42, composer 44 / 18 / 6 lines, bubble 17 and 6, 5-minute
grouping, text width −80, reply 50 and 80, page open 150 ms and 48, back at a third,
avatar rule and all fourteen colours, iPhone 60 / 16 / 15 / 14 / 12, iPhone bubble
16 and 8, margins, hold 120 + 200 ms, web 10-minute grouping and 400 ms hold.
