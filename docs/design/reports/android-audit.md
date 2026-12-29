# Android: what is there, and what the Expressive work changes

26 December 2026, by the Android manager. The `design-tells` skill in AUDIT mode; Android's bucket is
*convention*, so only integrity and temperature are judged, not the arrangement. Sources for Google's
numbers: [`platforms/google-android.md`](../platforms/google-android.md); switch, slider, sheet and pressed
corners I read myself in Google's Compose Material 3 1.5.0 token files.

**What I ran.** `check.mjs all --platform android`: 66 screens, 228 states, 3 combinations, no problems, and I
looked at the pictures. My own pictures of nine controls held down and of the section strip, a page opening
and closing, a sheet opening and a page dragged back, frame by frame. The contact sheets are in
`.design-shots/android-audit*` (not committed). Nothing was seen on a phone.

> **Changed after the audit.** Send does not grow in where the microphone was, menus, questions and the undo
> bar have no movement of their own, and sheets keep 260 ms in and 200 out: the directors voted so
> (`docs/decisions/2026-12-26-rnd-round-1.md`). Where this page says otherwise, the vote stands.

## Verdict

The base is good and stays: tone instead of outlines, round people and square rooms, one filled button. The scanner
found 2 candidates and both are justified. What is missing is an **answer**. Under a thumb and in the sun a held
control looks the same as one at rest, "on" is told by brightness alone in black and white, and Back does
not move until the finger has left the glass.

## Findings

Contrast is between the two tones a person has to tell apart, black and white palette.

| # | Finding | Where | Cat. | Verdict | Why | Fix |
| --- | --- | --- | --- | --- | --- | --- |
| 1 | A held control barely changes | `kit.css` `:active` rules | D | Integrity | Held against rest: row 1.16 dark, 1.17 light; call key 1.16, 1.19; plain button 1.17, 1.11; tab 1.09, 1.07. In the sun that is nothing, and the thumb covers it | The corner tightens from 16 to 8, and rows, tabs and icon buttons take `--pressed` (1.26 to 1.39) |
| 2 | Back does not follow the finger | `kit.js`, page dragged right | D | Integrity | Page transform is `none` through the whole drag; it only jumps on release. `MOTION.md` promises the page moves under the finger | The page follows, and the one behind it is already there |
| 3 | The tab bar is cut off its page | `runtime.js` `paint` | D | Integrity | Opening a chat, the bar is gone in frame 0 and leaves a hole; going back, it lies over the chat from frame 0 | The bar travels with its page |
| 4 | A sheet leaves in one frame | `runtime.js` `closeOverlay` | D | Integrity | It rises in 260 ms and vanishes in none, and the scrim is at full strength in frame 0. Where it went is not told | It goes back down, the scrim fades |
| 5 | "On" is told by brightness only | switch | D | Integrity | Without a colour, white with a black ball against grey with a black ball has to be learned | Google's tick inside the thumb |
| 6 | One-of-several looks like a plain list | `radioRow`: theme, privacy, groups, data limit, report, new owner | D | Integrity | Only the chosen row has a sign, so the others do not look like choices | Google's radio: a ring on every row, a dot in the chosen one |
| 7 | The active tab is a small sign | tab bar | A | Default | 24 px of filled icon at arm's length | A pill 56 by 32 behind it, in tone, never in colour. The bar stays docked |
| 8 | The pull on a sheet is a secret | `.sheet-head` | D | Integrity | The head can be pulled down and nothing says so | Google's handle, 32 by 4 |
| 9 | A scrolled page has no edge | headers under a list | D | Integrity | Rows are cut in half against the same tone | The bar takes `--bar` once something is under it |
| 10 | No edge between two pages in the dark | page opening | D | Integrity | Both are `#0C0C0C`: at 60 ms the list's words run into the chat's | The covered page dims while it moves |
| 11 | Mic becomes send in one frame | composer | A | Default | Two buttons swap places with no sign that it is one place | Send grows in where the mic was |
| 12 | Text size is a thin line with a ball | `you/appearance` | A | Default | The person it is for sees it worst, and it does not show how much is chosen | Google's slider: 16 tall, filled up to the handle, five stops |
| 13 | New message covers a time and a tick | chat list | B | Justified | One row at a time, and the list scrolls clear of it (88 px at the end). Hiding it while scrolling would take it from the people who find it slowly | none, keep |
| 14 | Popup menus are not used on Android | `kit.openMenu` | | Justified | No app screen opens one, only the specimen. Every menu is a sheet, reachable by a thumb | a small dressing, no more |
| 15 | The turning mark is on no real screen | `kit.working` | | Justified | Waiting is told by the thing itself breathing | none, keep |
| 16 | `blur(14px)` | `kit.css:342` | A | Justified | A photo's own preview, named in `DIRECTION.md` | none, keep |

By category: D 9, A 4, B 1, no category 2. The three worth most: 1, 2, 6.

## The idea

**A corner is an answer, and it says two things only: held is tight, on is round.** Every control rests at 16. Under
the finger it tightens to 8; switched on it goes fully round. The same two words on a button, a key in a call,
a tab, a playing voice message, the mic that is recording. Google uses both moves; making them the only two, and
giving them one meaning each, is ours. A corner is seen beside the thumb and in the sun, where a change of tone is
not. People stay round and rooms stay square: those are pictures, not controls.

**Springs that do not bounce.** Google ships two sets; ours is the *standard* one, and its last 0.15% of overshoot is
cut off, so nothing passes its end. That keeps brand rule 3 ("settles, never bounces"). The rule also says "no
springs": the words need the owner's nod when this goes into `BRAND.md`, the behaviour does not change.

**Light still means "true".** ТОБ, НАФАС and ЧАРХ are untouched.

## The shared words

In `kit/android/0-base.css` and `0-base.js`, already in place; the check is clean with them.

| | Google | Sakina on Android |
| --- | --- | --- |
| Tab bar, app bar | 64 | 64 (320 wide or turned: 60 and 56, as before) |
| Control at rest | round, or 12 to 16 | 16 |
| Held | 8, 12 or 16 by size | 8; 12 when taller than 56 |
| Switched on | round | round |
| Sheet, dialog | 28 | 28 |
| Small, part, whole screen | standard spring 1400, 700, 300 | 150, 210, 320 ms |
| Colour and fading | 3800, 1600 | 130, 190 ms |

Titles stay 20, not Google's 22: five sizes are enough. The main button at the foot is 56 tall.

## Switched off on a 3 GB phone

`data-slow` on `#phone`; add `&slow=1` to an address to see it. In the app: `ActivityManager.isLowRamDevice()`,
or a total of about 3 GB.

| Off | What is there instead |
| --- | --- |
| A corner's way from 16 to 8 | It changes in one step, the tone too |
| A neighbour giving way to a held button | Both keep their width |
| The pill travelling along the tabs | It stands at the new tab |
| Dimming of the covered page | The page only moves |
| Dialogs growing in | They fade in |
| A bar's change of tone | At once |

Kept there: the strip, pages, sheets and Back under the finger, because they only move finished pictures. Never on any
Android: blur, glass, ripples, Google's morphing loader, overshoot.

## Five people

| Files in `kit/android/` | Part |
| --- | --- |
| `bars.*` | tab bar, new message, app bars |
| `controls.*` | buttons, rows, switch, radio, check, slider, call keys |
| `writing.*` | composer, recording, voice, swipes |
| `layers.*` | sheets, dialogs, menus, snack |
| `movement.*` | pages, the tab bar's travel with them, Back under the finger |

## For the owner

Nothing blocks the work. Two things to confirm when it is looked at: the words "no springs" in brand rule 3, and
a tone behind the active tab (`DIRECTION.md` says it is "a filled icon, never a coloured one").
