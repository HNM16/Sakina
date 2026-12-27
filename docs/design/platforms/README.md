# iPhone, Mac, Android: what each has, how it is built, what it costs

26 December 2026. Windows has only a brief so far, and it waits until the phones are out: [windows.md](windows.md). The places, the words, the colours and what a gesture does are the same
on all three. This page is about the surface only. Numbers and sources are in
[flutter.md](flutter.md). **Everything here is a design in a browser: nothing of it is in the
app, and we have not tried it on a real phone or a real Mac.**

## What each platform has

- **iPhone** (`../app/kit/ios/`). Glass on what floats: tab bar, header buttons, the writing
  field, menus, sheets, call buttons. The page runs beneath it. Messages and lists are never glass.
- **Mac** (`../mac/`). A real Mac window: list on the left, chat in the middle, details on the
  right, menu bar, shortcuts, small windows. The side panes, toolbar, writing field and menus are glass.
- **Android** (`../app/kit/android/`). Google's current style, no glass. Bars stay docked.
  Controls tighten while held and turn round when on. Meant for a phone with 3 GB of memory.

Glass turns solid for people who ask for less transparency or more contrast.

## How to build it in Flutter

| | Take | Do not take | We lose |
|---|---|---|---|
| iPhone, Mac | Glass drawn by Flutter, behind one widget of our own with three looks: glass, plain blur, solid. Inside it `liquid_glass_widgets`, held at one exact version, until Flutter ships its own. On the Mac, Flutter's `PlatformMenuBar` as well. | Apple's own bars placed inside Flutter: scrolling stutters, and VoiceOver cannot reach some of them. | The way Apple's glass bends light and flows together, and the system's glass slider. |
| Android | Google's `material_ui` for buttons and springs. We draw the bars, switch, sheet, menu and fields. | Kits by third parties. | Nothing in the design. |

## What it costs

- **Speed.** About 2 ms a frame for glass bars on an iPhone 16 Pro: the package author's own
  number. Older iPhones and battery: nobody has published a number. Measure before saying yes.
- **Moving to `material_ui`.** 38 automatic fixes in 35 files on a copy of the app, one by hand,
  and the analyzer was then clean. Not run on a phone.
- **A few lines of Swift** on iPhone and Mac: Flutter does not pass on "Reduce Transparency".
- **A fault to repair first.** The app ignores "Reduce Motion" on iPhone today
  (`apps/mobile/lib/src/motion.dart:150`). On the Mac, Flutter does not report it at all.
- **The Mac app does not exist yet.** The project can be generated and the plugins have a Mac
  side. It still needs permission for network and files, notification settings, the camera taken
  out of the attach menu, and Apple's push set up. It can only be built on a Mac.

## The order we suggest

1. Reduce Motion, then `material_ui`. Both help everybody.
2. The glass widget with only its solid look, on every floating part.
3. Glass on one screen, the chat, measured on an old iPhone. Too slow there: plain blur or solid.
4. Android's shapes, on a 3 GB phone. The Mac last.
