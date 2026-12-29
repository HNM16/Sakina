# Apple on the Mac: Liquid Glass and what a messenger owes it

Read 26 December 2026. Current system: macOS 27 Golden Gate (27.0 on 14 September,
27.3.1 on 21 December, 27.4 in beta) ([releases](https://developer.apple.com/news/releases/)).

`HIG` below means a page under
`https://developer.apple.com/design/human-interface-guidelines/`.
*(search)* means I saw only the search engine's summary, not the page.
*(our reading)* is mine, not Apple's.

## The material

- Glass is for controls and navigation above content, never for content, and used
  sparingly. *Regular* for text-heavy things (sidebars, popovers, alerts); *clear*
  only over rich media, with a 35% dark layer if the media is bright ([HIG materials](https://developer.apple.com/design/human-interface-guidelines/materials)).
- No custom backgrounds behind toolbars, split views, sheets or popovers. Standard
  SwiftUI, UIKit and AppKit parts get glass by themselves. Test with Reduce
  Transparency and Reduce Motion ([Adopting Liquid Glass](https://developer.apple.com/documentation/technologyoverviews/adopting-liquid-glass)).
  *(our reading)* A UI that draws itself, such as Flutter, gets none of this free.
- macOS 27: a user slider from ultra clear to fully tinted, a darker edge, brighter
  highlights; a "show borders" setting custom controls can follow. An app rebuilt
  with Xcode 27 gets the new design; the opt-out is being removed
  ([State of the Union](https://developer.apple.com/videos/play/wwdc2026/102/)).

## Window, sidebar, toolbar, inspector

- macOS 27: sidebars reach the window edges again (26 floated them), content still
  flows behind, the selected row is semibold; bordered toolbar items over the sidebar
  are glass ([WWDC26 AppKit](https://developer.apple.com/videos/play/wwdc2026/289/)). Sidebar icons
  take the accent colour again; every window has one tighter corner radius; a uniform
  toolbar appears when content scrolls under it ([State of the Union](https://developer.apple.com/videos/play/wwdc2026/102/)).
- The radius: Apple gives no number. Third parties say 20 pt
  ([Macworld](https://www.macworld.com/article/3296283/macos-tahoes-enormous-window-corner-radii-make-so-much-sense-now.html), search),
  against 26 pt in macOS 26 ([Gamery](https://gamery.app/blog/liquid-glass/), search). Unconfirmed.
- Nested corners are concentric with their container ([WWDC26](https://developer.apple.com/videos/play/wwdc2026/289/)).
- macOS 26 brought: inspector as edge-to-edge glass beside content; mini to medium
  controls rounded rectangles, large and extra large capsules; heights slightly taller,
  no numbers ([WWDC25 AppKit](https://developer.apple.com/videos/play/wwdc2025/310/)).
- Scroll edge effect: only where content scrolls under floating parts, one per pane,
  panes' effects the same height; automatic is the choice, and is more opaque under
  busy toolbars and loose text ([HIG scroll views](https://developer.apple.com/design/human-interface-guidelines/scroll-views)).
- Sidebar: at most two levels; row, text and icon size follow the user's small,
  medium or large setting; icons follow the user's accent colour; may hide itself as
  the window narrows; do not hide it by default; nothing critical at its bottom
  ([HIG sidebars](https://developer.apple.com/design/human-interface-guidelines/sidebars)).
- Split view: divider 1 pt; minimum and maximum pane widths; a hidden pane comes back
  by button, menu command and shortcut ([HIG split views](https://developer.apple.com/design/human-interface-guidelines/split-views)).
- Toolbar: leading (sidebar button, back, title), centre, trailing (inspector, search,
  More); about three groups at most; one prominent action, trailing; title under 15
  characters and never the app's name; no hand-made overflow menu; every item also in
  the menu bar ([HIG toolbars](https://developer.apple.com/design/human-interface-guidelines/toolbars)).
- Search: trailing in the toolbar for searching across columns; top of the sidebar
  when it filters the sidebar ([HIG search fields](https://developer.apple.com/design/human-interface-guidelines/search-fields)).
- Windows: use the system frame and buttons, do not imitate them; inactive windows
  have grey buttons and no vibrancy; offer "open in new window" from the context or
  File menu, not by default ([HIG windows](https://developer.apple.com/design/human-interface-guidelines/windows)).
- **Minimum window size: Apple publishes no number** in what I read. Set a minimum and
  a maximum yourself (said in the visionOS section of [HIG windows](https://developer.apple.com/design/human-interface-guidelines/windows)
  and [HIG layout](https://developer.apple.com/design/human-interface-guidelines/layout)); avoid essential controls at the
  bottom edge of a Mac window ([HIG layout](https://developer.apple.com/design/human-interface-guidelines/layout)).
- Full screen: the system's own, Control-Command-F ([HIG](https://developer.apple.com/design/human-interface-guidelines/going-full-screen)).

## Sheets, popovers, alerts, settings

- Sheet: modal rounded card over a dimmed window, one at a time; other windows stay
  usable ([HIG sheets](https://developer.apple.com/design/human-interface-guidelines/sheets)).
- Popover: a few related tasks, one at a time, never a warning; may be dragged off into
  a panel ([HIG popovers](https://developer.apple.com/design/human-interface-guidelines/popovers)).
- Alert: app icon shown; up to three buttons; default on the trailing side, Cancel
  leading; Esc or Command-Period cancels; no alert for common undoable actions
  ([HIG alerts](https://developer.apple.com/design/human-interface-guidelines/alerts)).
- Settings: from the app menu and Command-Comma, its own window, a fixed toolbar of
  panes, title = pane, minimise and zoom dimmed, reopens on the last pane
  ([HIG settings](https://developer.apple.com/design/human-interface-guidelines/settings)).

## Menus

- Order: app, File, Edit, Format, View, the app's own, Window, Help. Always the same
  items, disabled rather than hidden ([HIG menu bar](https://developer.apple.com/design/human-interface-guidelines/the-menu-bar)).
- macOS 27 **hides menu item symbols by default**, in the menu bar and context menus;
  a few system items keep them ([release notes](https://developer.apple.com/documentation/macos-release-notes/macos-27-release-notes)).
- Context menu: short, about three groups, one submenu level, unavailable items hidden,
  **no shortcuts shown**, everything also reachable elsewhere ([HIG](https://developer.apple.com/design/human-interface-guidelines/context-menus)).
- Title-style capitals in English; an ellipsis when more input is needed ([HIG menus](https://developer.apple.com/design/human-interface-guidelines/menus)).
- Menu bar extra: menu bar is 24 pt high; open a menu, not a popover; the person decides
  whether it is there; it can be hidden by the system ([HIG menu bar](https://developer.apple.com/design/human-interface-guidelines/the-menu-bar)).

## Sizes, type, pointer, touch

- Controls: default 28 x 28 pt, minimum 20 x 20; about 12 pt padding around bezelled,
  24 pt around bare ones ([HIG accessibility](https://developer.apple.com/design/human-interface-guidelines/accessibility)).
  [HIG buttons](https://developer.apple.com/design/human-interface-guidelines/buttons) still says 44 x 44 "as a general rule".
- Text: default 13 pt, minimum 10; body 13/16, headline 13 bold/16, subheadline 11/14.
  **No Dynamic Type on macOS** ([HIG typography](https://developer.apple.com/design/human-interface-guidelines/typography)).
  Contrast 4.5:1 to 17 pt; aim for 200% enlargement ([HIG accessibility](https://developer.apple.com/design/human-interface-guidelines/accessibility)).
- Focus: ring on text and search fields, filled row in lists (accent when focused,
  grey when not) ([HIG focus](https://developer.apple.com/design/human-interface-guidelines/focus-and-selection)). Buttons show a tooltip on hover
  ([HIG buttons](https://developer.apple.com/design/human-interface-guidelines/buttons)).
- **There is now a touch Mac** (MacBook Pro, announced 28 October 2026)
  ([Apple](https://www.apple.com/newsroom/2026/10/apple-unveils-groundbreaking-macbook-pro-with-proled-xdr-display/), search).
  Essential hover-only controls must appear on a tap near them and be in the context
  menu (touch and hold); do not show them all the time instead
  ([HIG pointing devices](https://developer.apple.com/design/human-interface-guidelines/pointing-devices), updated 28 October).

## Keyboard

Standard, not to be reused ([HIG keyboards](https://developer.apple.com/design/human-interface-guidelines/keyboards)): Cmd-N new, Cmd-W
close window, Cmd-Q quit, Cmd-Comma settings, Cmd-F find, Option-Cmd-F jump to the
search field, Cmd-G next, Cmd-H hide, Cmd-M minimise, Cmd-` next window,
Control-Cmd-F full screen, Option-Cmd-T toolbar, Control-Cmd-Space characters,
Cmd-A/C/V/X/Z, Esc cancel. Own shortcuts: only for frequent actions, Command first,
avoid Control; write modifiers as Control, Option, Shift, Command. Support Full
Keyboard Access.

## Drag, right click, several windows, narrow

- Drag image after about 3 pt, translucent; highlight only places that accept; move
  within one container, copy between containers or apps; Option forces copy; count
  badge for several; allow dragging out of an inactive window and into Finder
  ([HIG drag and drop](https://developer.apple.com/design/human-interface-guidelines/drag-and-drop)).
- Telegram *Desktop* (not the native Mac app): Ctrl-J contacts, Ctrl-F in chat,
  Ctrl-PageDown or Alt-Down next chat, Ctrl-Up reply, Ctrl-0 Saved Messages, Ctrl-K
  link, Esc back ([wiki](https://github.com/telegramdesktop/tdesktop/wiki/Keyboard-Shortcuts), search, old page).
- Telegram's desktop apps narrow to one column
  ([2014 post](https://telegram.org/blog/desktop-compact), search).

## Notifications and Dock

- Ask permission; the badge counts unread only; no banner for what is in front; up to
  four actions; avoid private content and give a neutral text for hidden previews
  ([HIG notifications](https://developer.apple.com/design/human-interface-guidelines/notifications)).
- Messages are *communication notifications* (sender's picture with the app icon),
  through SiriKit intents ([HIG](https://developer.apple.com/design/human-interface-guidelines/managing-notifications)).
- Dock menu: open windows and a few actions such as new message ([HIG](https://developer.apple.com/design/human-interface-guidelines/dock-menus)).
- Icon: square 1024 x 1024 px layers, the system masks; Icon Composer; default, dark,
  clear and tinted (light and dark) ([HIG app icons](https://developer.apple.com/design/human-interface-guidelines/app-icons)).

## Outside the App Store

- Apple Developer Program, **99 USD a year**, local price may differ; some regions
  cannot enrol. A company needs to be a legal entity with a D-U-N-S number and its
  own website; an individual appears under their legal name
  ([enrollment](https://developer.apple.com/support/enrollment/)).
- Fee waiver: nonprofits, accredited schools, government; not individuals
  ([waivers](https://developer.apple.com/help/account/membership/fee-waivers/)).
- Sign with a Developer ID certificate (Account Holder creates it), hardened runtime,
  secure timestamp, then notarise with `notarytool` and staple; usually under an hour;
  it is a malware scan, not App Review ([notarizing](https://developer.apple.com/documentation/security/notarizing-macos-software-before-distribution)).
- Unsigned or unnotarised: since macOS 15 no Control-click bypass; the person must go
  to System Settings > Privacy & Security ([Apple, 6 August 2024](https://developer.apple.com/news/?id=saqachfa)).
- Developer ID apps get push, communication and time-sensitive notifications, but **not
  Sign in with Apple** ([capabilities](https://developer.apple.com/help/account/reference/supported-capabilities-macos/)). Push needs a provisioning
  profile; if it expires the app will not open (18 years). A revoked certificate stops
  installed apps ([Developer ID](https://developer.apple.com/support/developer-id/)).
- macOS 26 was the last for Intel Macs ([State of the Union](https://developer.apple.com/videos/play/wwdc2026/102/)).
  *(our reading)* Ship a universal build while Intel owners on 26 matter.

## Could not confirm

- `support.apple.com` and `faq.whatsapp.com` are outside this session's allowed
  network, so Apple Messages' and WhatsApp's Mac shortcuts are missing. Both hosts
  would need to be allowed in the session's network settings.
- Numbers for window radius, toolbar height, sidebar width, minimum window size.
- What the native Telegram Mac app does today with shortcuts, windows and dropped files.
- Whether a developer in Tajikistan can enrol and pay.
- How an app outside the store updates itself (not researched).
