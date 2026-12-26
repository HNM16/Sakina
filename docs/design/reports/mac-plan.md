# Sakina on the Mac: what is there, and the plan

Mac team, 26 December 2026. A design in a browser, not an app: nothing here was
built for macOS, and nobody has looked at it on a Mac.

![Four pictures of the proof: night with details, day with a menu, no sidebar, one column](mac-reference.png)

The picture is a proof of the material and the proportions, drawn on the real
foundation with throwaway parts. The people and messages are the prototype's samples.

## What is there now

Twenty pictures taken of the phone design, two of them at 1280 by 800.

| On a Mac screen today | Why it does not do |
|---|---|
| One 600 px column in the middle. The list or the chat, never both. | Every answer costs a trip back. A Mac has room for the list, the chat and the details. |
| Four sections stretched over 1280 px at the bottom | Far from the pointer's work, and nothing on a Mac lives there. |
| Rows of 72, buttons of 48, text of 16 | Thumb sizes. A pointer needs 28, Apple's text is 13. |
| Nothing answers to the pointer: no hover, no tooltip | You cannot tell what can be pressed until you press it. |
| Right click opens a sheet from the bottom | On a Mac a menu opens where you clicked. |
| No shortcuts, no menu bar | Half of a Mac is used from the keyboard. |
| Settings, a call and signing in fill the window | On a Mac each is a small window of its own, and the chat stays in reach. |
| «Как на телефоне», «Выйти на этом телефоне?» | Wrong on a Mac. Those lines need their own words. |
| No glass | Asked for on 26 December. |

What is good and stays: round people and square rooms, the pictures, five complete
colour sets, bubbles and their rhythm, the clock of the other person, sizes before a
download, the question at night, the words.

## The idea

**The list and the chat stand side by side, and nothing is more than one press or one
key away.** The Mac's glass is on the two panes and the bar, so the desktop shows
through where you steer and never where you read.

- The desktop shows through the sidebar and the details. Messages pass under the chat's
  bar and under the field. Menus and popovers are glass. Messages, rows, sheets and
  windows with settings are solid.
- Arrangement, words and meaning of each action come from the phone. What a thumb did by
  holding, the right button does. Dragging a message left with two fingers still replies.
- Black and white is the default. The other four sets are in the bench.

## What is laid

Four files, so that five people can start at once and share none of them.

| File | What it is | Owner from now on |
|---|---|---|
| `docs/design/mac/index.html` | the page | 1 |
| `docs/design/mac/0-base.js` | the contract: state, parts, windows, commands, menus, scenes. Its header is the manual. | 1 |
| `docs/design/mac/0-base.css` | glass, sizes for a pointer, the window and its movement | 1 |
| `tools/design-lab/mac.mjs` | puts the page together, photographs it, measures it | 5 |

```
node tools/design-lab/mac.mjs                         docs/design/sakina-mac.html, one file
node tools/design-lab/mac.mjs list                    the scenes
node tools/design-lab/mac.mjs check chat,reply --out .design-shots/mac-chat
        --colors anor|zardolu|lojvard|firuza  --glass clear|tinted|solid
        --prefer transparency|contrast|motion  --theme  --lang  --size  --ts 1.5  --quick
```

The phone's tokens, colour sets, fonts, icons, parts, people, messages and words are
loaded from `docs/design/app`, not copied. Its screens are not loaded.

## The material, in numbers

| | Night | Day |
|---|---|---|
| Regular | blur 30, saturation 1.7, contrast .5, brightness .5, tint 60% | blur 30, 1.45, .5, 1.65, tint 68% |
| Clear | blur 14, 1.7, .5, .5, tint 40% | blur 14, 1.25, .5, 1.8, tint 48% |
| Tinted | tint 90% | tint 90% |
| Solid | no filter, full tone | the same |

- Tint is `--bar`, in menus and popovers `--menu` at 76% (clear 74, tinted 92). The two
  tall panes blur 2.2 times as much, so they take the desktop's colour and not its shapes.
- Contrast and brightness press the range of light together before the tint. That is what
  keeps words readable over a white and over a black desktop.
- Quiet words on glass are 84% ink, 94% on clear glass.
- Solid also for Reduce Transparency, for Increase Contrast, and for a window that is not
  in front.
- Never on glass or on what holds it: `opacity`, `filter`, `clip-path`. Each of them cuts
  the glass off from what is behind. Glass is moved with `transform`.

Apple's lensing, and the way its pieces of glass flow into each other, are not here.
Flutter cannot promise them ([flutter.md](../platforms/flutter.md)), so the design does not.

## Sizes

Screen 1280 by 800: menu bar 24, main window 1120 by 676 in the middle, bench 48.
Window: corner 20 (from the press, not from Apple), smallest 380 by 480, one column under
640. Sidebar 280 (240 to 360), details 280, bar 52. Button 28 with an 18 icon, never under
20. Menu: corner 13, rows 24. Popover 16, sheet 16. Text 13/16, message 14/20, title 15/20,
small 12/16, numbers 11/14. Movement 120, 180 and 260 ms on `--settle`; nothing bounces.

## Commands

One list. The menu bar, the shortcuts, the buttons and the tooltips all read it. The number
is the package that registers the command.

| Menu | Commands |
|---|---|
| Sakina | `about` 4, `settings` ⌘, 4, `sign-out` 4, `hide` ⌘H 1, `quit` ⌘Q 1 |
| file | `new-message` ⌘N 3, `attach` ⌘O 2, `close-window` ⌘W 1 |
| edit | `undo` ⌘Z, `cut` ⌘X, `copy` ⌘C, `paste` ⌘V, `select-all` ⌘A 5; `find-here` ⌘F, `find-next` ⌘G, `find-previous` ⇧⌘G 3; `search` ⌥⌘F 1 |
| view | `list-chats` ⌘1, `list-calls` ⌘2, `list-archive` ⌘3, `toggle-sidebar` ⌃⌘S, `toggle-details` ⌥⌘I, `full-screen` ⌃⌘F 1; `text-larger` ⌘+, `text-smaller` ⌘−, `text-normal` ⌘0 4 |
| chat | `next-chat` ⌥⌘↓, `previous-chat` ⌥⌘↑, `mark-read` ⇧⌘U, `mute`, `pin`, `archive-chat`, `delete-chat` 1; `call` 4 |
| message | `reply` ⌘R, `edit-message`, `copy-message`, `forward`, `record`, `delete-message` ⌘⌫ 2 |
| window | `minimize` ⌘M, `zoom`, `show-main` 1; `next-window` ⌘` 5 |
| help | `shortcuts` ⌘/ 5 |

In a browser on a Mac, ⌘N, ⌘W, ⌘Q, ⌘H, ⌘M and ⌘` belong to the browser or to macOS. The
menu bar does the same things, and the list of shortcuts says so.

## Five packages

| | Files | Scenes |
|---|---|---|
| 1 The window and the list | `0-base.*`, `index.html`, `1-frame/` | main, list-focus, list-empty, offline, narrow, narrow-chat, row-menu, calls, archive, sidebar-hidden, closed |
| 2 The chat | `2-chat/` | chat, chat-group, writing, message-menu, reply, edit, attach, drop, recording, late, delete, forward, chat-new, chat-none |
| 3 Finding, new message, details | `3-find/` | search, search-none, find-in-chat, person, room, room-person, new-message, new-message-results, new-message-none |
| 4 The other windows | `4-windows/` | sign-in, sign-in-code, sign-in-wrong, sign-in-offline, call-incoming, call-calling, call, call-weak, call-night, settings, six more settings scenes, sign-out, about |
| 5 Menu bar, keyboard, the check | `5-keys/`, `mac.mjs` | menu-bar, menu-off, tooltip, notice, notice-reply, shortcuts, keyboard |

They meet only in the contract. A page without one of them still works: a missing part is
an empty place, a missing command is named by the check as `dead control`.

The full briefs went to the coordinator with this report.

## What this design needs from others

One change outside our folders, in `.gitignore`, below its two lines about the design lab:

```
docs/design/mac/dev*.html
docs/design/sakina-mac.html
```

Nothing in the shared kit. Two things we do in our own folder so as not to ask: the Mac's
text and control sizes are written over the kit's under `#phone.mac`, and the sidebar
button, which the icon set lacks, is drawn by us in `1-frame/`.

## Left out, and why

- **Explore.** One section fewer in the first window. It is about channels, and nothing in
  the daily work of the four people depends on it at a desk.
- **Making a group or a channel.** Three pages on the phone. The new message list does not
  show those rows, so nothing there is dead.
- **Photo and video in their own window.** A press on a photo does nothing yet, so it is
  not a button on the Mac. Comes next.
- **A chat in its own window.** Apple wants it offered, not on by default. After the first
  window is approved.
- **The Dock, the Mac's file panel, its emoji panel, Control Center.** macOS draws them. We
  do not imitate them. A closed window comes back by a button with words.
- **Apple's font and symbols.** Not ours to ship. IBM Plex Sans has ғ ӣ қ ӯ ҳ ҷ.
- **The Mac with a touch screen.** Read in the research, sizes not checked for it.
- **The app itself,** signing, notarisation, the store.

## What was run, and what it showed

- Twenty pictures of the phone design. Listed above.
- The proof in five scenes, night in Russian and day in Tajik, each over the lake, a white
  and a black screen. Contrast is read from the picture, on what is really behind the words.
  First run: quiet words on glass 4.03 to 4.45, the red word in a menu 4.21. After the
  numbers above: no problems.
- The same for anor and lojvard on regular glass, zardolu on clear, and black and white on
  clear, tinted and solid. Clear glass failed on the red word in the menu (4.11 to 4.41);
  the menu's tint went to 74% and the red moved 16% towards the ink. Zardolu and black and
  white on clear were run again and passed. Firuza was run on two scenes and passed. Anor,
  lojvard and firuza have not been run on clear.
- Reduce Transparency, Increase Contrast and Reduce Motion, each switched on in the
  browser: no problems.
- By script: windows open, drag, close and give the focus back; a menu by arrows and
  letters; a sheet closed by Esc; undo; crossing 640; both panes opening and closing in
  about 260 ms; the browser's history is left alone. No errors, no missing words.
- One file of 1.07 MB was built, opened from disk and removed again: an empty window with no
  errors, because the parts are not made yet.

- Text at one and a half times in three scenes: no problems, but the bar was too tight for two
  lines, so its height now follows the text (52, and 68 at that size).

Not done: any look on a real Mac, Safari, VoiceOver, the shortcuts against a Mac browser. The
whole grid of colours and glass is in package 5's brief.
