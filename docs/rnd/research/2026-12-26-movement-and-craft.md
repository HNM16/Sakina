# Movement and design craft

R&D notes, 2026-12-26. Analyst: movement and design craft.

**Read this first**

- Nothing here was watched on a phone. Our side comes from reading code and looking at
  the screen pictures in `.design-shots/all/` (night sheets 1 to 4, 6, 7 and day sheet 2).
- `runtime.js` and `stage.css` were being edited while I read. The slide between tabs is
  not reviewed.
- `docs.flutter.dev` and `discord.com` are outside this session's network. They would
  have to be allowed in the network settings. Flutter facts below come from the copy
  of Flutter 3.47.2 installed here. Discord facts come from a search summary only.
- **Guess** marks my own judgement or general familiarity that I did not check.

## The short answer

Our timings are in a sensible range. The gap is elsewhere:

1. Little follows the finger. Going back is a swipe, then a film of a page leaving.
2. Things arrive with movement and leave with none. Sheets, dialogs and menus blink out.
3. The moments a messenger repeats all day (sending, archiving, opening a photo) have
   no movement at all in the new design.
4. On Android the shipping app has set aside the phone's own back preview.

## What good looks like now

### Apple

- The talk the craft still rests on is
  [Designing Fluid Interfaces](https://developer.apple.com/videos/play/wwdc2018/803/)
  (2018). Highlight on touch down but confirm on lift. Keep content attached to the
  finger. Let any movement be interrupted and redirected. On release, carry the
  finger's speed into the animation and decide the destination from where it would
  coast to. Resist softly at an edge. Start springs with no overshoot (damping 100%),
  and add a little only when the gesture itself had momentum. Keep sound, touch and
  picture together.
- The current [motion guideline](https://developer.apple.com/design/human-interface-guidelines/motion):
  keep feedback brief; "generally avoid adding motion to UI interactions that occur
  frequently" beyond what the system gives; "don't make people wait for an animation
  to complete before they can do anything".
- iOS 26 lets people [swipe back from the middle of the screen](https://www.macrumors.com/2025/06/10/ios-26-tweaks-swipe-back-gesture/),
  not only the edge. Developers talk about it as a second gesture
  [next to the edge one](https://developer.apple.com/forums/thread/791605).
- iOS 27 [adjusts Liquid Glass](https://www.macrumors.com/2026/06/10/how-liquid-glass-is-changing-in-ios-27/)
  (a transparency slider, icons). I found nothing about new motion rules. Glass is
  banned by our direction anyway.

### Design awards

- The [2026 Apple Design Awards](https://www.apple.com/newsroom/2026/06/apple-reveals-winners-of-the-2026-apple-design-awards/)
  gave Interaction to Moonlitt (a moon phase app) and Sago Mini Jinja's Garden (a
  children's game). The [finalist page](https://developer.apple.com/design/awards/)
  praises swipe controls that are "immediately responsive", haptic scroll wheels, and
  in one winner settings that let players ease both motion and touch feedback.
- A [Japanese article](https://gori.me/apps/iphone-app-news/167222) says the Moonlitt
  team spent months on slider feel and small vibrations. I saw only a search summary.
  Apple's [own interview](https://developer.apple.com/news/?id=v1nphz91) says little
  about how.
- Google Play's [best of 2025](https://blog.google/products/google-play/best-apps-games-2025/)
  has no design or motion award.

### Android: Material 3 Expressive

Movement is described by springs, not durations. Two kinds: *spatial* (moves and
resizes, may overshoot) and *effects* (colour and opacity, never overshoots)
([overview](https://m3.material.io/styles/motion/overview/how-it-works)). The
[expressive values](https://raw.githubusercontent.com/androidx/androidx/androidx-main/compose/material3/material3/src/commonMain/kotlin/androidx/compose/material3/tokens/ExpressiveMotionTokens.kt):

| Spring | Spatial damping / stiffness | Effects damping / stiffness |
| --- | --- | --- |
| fast | 0.6 / 800 | 1.0 / 3800 |
| default | 0.8 / 380 | 1.0 / 1600 |
| slow | 0.8 / 200 | 1.0 / 800 |

Our brand rule bans bounce, so take the model and not the overshoot: damping 1.0, and
springs only where a finger lets go. At stiffness 500 such a spring is within 1% of
rest in about 0.3 s (my arithmetic).

### Android: predictive back

- With gesture navigation, the screen previews where Back will go while the thumb is
  still down, and the person can change their mind.
- [Design numbers](https://developer.android.com/design/ui/mobile/guides/patterns/predictive-back):
  the leaving screen scales 100 to 90% and is gone by 35% of the gesture; the next
  one enters from 110%; curve (0.1, 0.1, 0, 1); progress is eased so the start of the
  movement is easy to see; a fling runs the preview briefly before finishing.
- For apps targeting Android 16, the system's back animations are
  [on by default](https://developer.android.com/about/versions/16/behavior-changes-16),
  and an app that intercepts Back has to move to the new APIs.
- Flutter 3.47 already uses a predictive transition on Android by default, 450 ms
  ([source](https://github.com/flutter/flutter/blob/3.47.2/packages/flutter/lib/src/material/page_transitions_theme.dart)).

### Touch and sound

- Android's [haptics principles](https://developer.android.com/develop/ui/views/haptics/haptics-principles):
  less is more; use the named system constants; very subtle for frequent events;
  avoid one-shot vibrations, which buzz on cheap motors; no haptic is better than a
  buzzy one.
- **Guess:** Sakina needs no new sounds. "Stillness", shared phones and people asleep
  two hours ahead all argue for silence inside the app.

### 60 frames on a phone with 2 to 3 GB

- Android counts a frame over [16 ms as slow and over 700 ms as frozen](https://developer.android.com/google/play/vitals/render).
- Android 17 [kills an app that passes a memory limit](https://android-developers.googleblog.com/2026/06/prioritizing-memory-efficiency-steps-for-android-17.html)
  set by the phone's RAM. Pictures are usually the largest thing in memory, and the
  advice is to decode them at the size they are shown (search summary).
- Telegram [lets people switch effects off one by one](https://telegram.org/blog/power-saving),
  switches them off at a chosen battery level, and says it tested over 200 devices.
- Discord [reports](https://discord.com/blog/supercharging-discord-mobile-our-journey-to-a-faster-app)
  that on cheap Androids its chat list went blank while scrolling until it went back
  to its own list, and that changing emoji format got them to 60 fps (search summary).
- I found no recent write-up by a messenger team about 2 GB phones specifically.

## Our movement, place by place

"Design" is `docs/design/app`. "App" is `apps/mobile`, which is being replaced by the
design, so app findings are warnings for the rebuild.

### Following the finger

| Moment | Now | Proposed |
| --- | --- | --- |
| Back swipe, design | `kit.js` waits for the finger to lift, needs a third of the width, then plays a 320 ms slide. The page never moves under the finger. Speed is ignored. | Page tracks 1:1, list beneath moves from -33%. Finish if past a third, or faster than one screen width a second (Flutter's own threshold). Finish in 200 ms x distance left, return in 320 ms x distance, as Telegram Android does, with floors of 80 and 120 (theirs are 50 and 120; `docs/telegram/measurements.md`). |
| Back, app on Android | `theme.dart` forces the iPhone-style transition. It has a [20 px edge strip](https://github.com/flutter/flutter/blob/3.47.2/packages/flutter/lib/src/cupertino/route.dart), which on gesture navigation lies where the system takes the swipe (inference), and it does not follow the system gesture. | Keep the slide for opening, as the owner asked. Drive the same slide backwards from the system's back progress. |
| Back to the home screen, app | `shell.dart` sets `canPop: false` always and calls `SystemNavigator.pop()`. The system cannot preview home (inference from the Android rule above). | `canPop: true` when on the Chats list with nothing to close. |
| Back, app on iPhone | Edge only. iOS 26 apps also go back from mid-screen. | Right drag anywhere on a page. Reply is a left drag, so nothing collides. |
| Row swipe to archive | Distance only; fixed 180 ms return. | Also fire on a flick (over about 700 px/s and 40 px; guess). Settle from the finger's speed. |
| Sheet | Follows from the head, has a flick. Finishes in a fixed 180 ms; the dim behind does not change. | Finish by speed (120 to 250 ms). Dim fades with the sheet's position. |
| Reply swipe | 48 to count, hard stop at 80, as Telegram. | Keep. |
| Holding the mic | Only the "slide to cancel" words move. Sliding up 64 px locks, and nothing on screen says so. | A small lock above the mic that fills as the finger rises. |

### Arriving and leaving

| Moment | Now (design) | Proposed |
| --- | --- | --- |
| Page push | 320 ms, (.2,.75,.2,1), no shade | Keep time and curve. Add a shade up to 10% on the page beneath, as Telegram on iPhone does (`measurements.md`). |
| A second action during a slide | All touches refused for 330 ms; a second move deletes the leaving page at once | Refuse only a repeat tap for 120 ms. Back during a slide reverses from where it is. |
| Sheet in | 260 ms up; the dim appears in one frame (no CSS for `.scrim.enter`) | Dim fades over the same 260 ms |
| Sheet out (X, scrim, Back) | Removed instantly | 200 ms down with the dim. [Flutter's default](https://github.com/flutter/flutter/blob/3.47.2/packages/flutter/lib/src/material/bottom_sheet.dart) is 250 in, 200 out. |
| Dialog | Fades in 120 ms; vanishes | 100 ms fade out |
| Menu | Appears and vanishes | 120 ms grow from 0.95 at the button, 80 ms out |
| Undo bar | Appears and vanishes | 180 ms in, 120 ms out, 8 px of travel |

### The repeated moments

| Moment | Now (design) | Proposed |
| --- | --- | --- |
| Send | The bubble is simply there; older messages jump. The app has a lift (`EntranceFade`); the design has none. | Bubble rises about 24 px in 180 to 200 ms, older ones move with it, field clears in the same frame. Never block typing. |
| Message arrives while at the bottom | Jumps | Same, 180 ms. If scrolled up, nothing moves. |
| Archive, undo, delete, new message reorders the list | List is redrawn; rows jump | Gap closes or opens over 200 ms; the moved row slides |
| Mic turns into Send, jump-to-newest button | Instant swap | 120 ms fade and scale (small; guess that anyone notices) |
| Open a photo | Slides in like a page. Zoom is a button. No pinch, no drag down. The app rises from the bottom and has pinch only. | Grow from the thumbnail in 260 ms; pinch and double tap; drag down follows the finger and returns it to its bubble |

### Too decorative

- The app staggers chat rows in on first load (`chat_list_screen.dart`). **Guess:**
  the phone's own apps show a list at once, and on a cheap phone it only delays
  reading. Leave it out of the rebuild.
- The light pass, breath and turning mark are used sparingly and should stay. In
  `kit.css` the light pass animates `left`, and the switch thumb `left` and `width`.
  Both force layout each frame. Use transforms if the prototype's code is ever reused.

### Haptics

- The app sends `lightImpact`, `selectionClick`, `mediumImpact`, `heavyImpact`. Flutter
  maps these to key and clock tick constants
  ([source](https://github.com/flutter/flutter/blob/3.47.2/engine/src/flutter/shell/platform/android/io/flutter/plugin/platform/PlatformPlugin.java)).
  A failed send should use `errorNotification` (the system's REJECT, Android 11 up),
  with `heavyImpact` as the fallback on older phones.
- `SakinaHaptics` goes silent when reduce motion is on. On Android that setting is
  "Remove animations", which someone may use to make a slow phone feel quicker
  (guess). The phone has its own switch for touch feedback. Drop the gate.
- The prototype calls `navigator.vibrate(10)`, a one-shot. Do not copy it into the app.

### Cheap phones

- `media_bubble.dart` shows photos with `Image.file` and no decode size. We send up to
  2048 px wide (`media_service.dart`), so one 4:3 photo is about 12.6 MB in memory,
  and about eight fill
  [Flutter's 100 MiB picture cache](https://github.com/flutter/flutter/blob/3.47.2/packages/flutter/lib/src/painting/image_cache.dart).
  Decoding at bubble width needs roughly 1 to 2 MB each (my arithmetic).
- **Guess:** budget to hold on a real 2 GB phone: scroll 500 messages with under 1%
  of frames over 16 ms. No such phone has run Sakina yet.

## The look of the screens

What works: round people and square rooms read at once; the list scans; there is one
filled button per screen; sizes are shown before download.

- **Largest text cuts names.** In the specimen at the largest setting the list shows
  "Маҳаллаи Гул..." and two words of a preview. Grandfather is the one using it.
  From about 1.3 times, let the name take two lines or drop the time under it, and
  shrink the 52 px picture.
- **Mobile data page** is a wall of figures. A single thin bar under "66 МБ из 200 МБ"
  would answer the question at a glance. **Guess**; it is not a stat tile.
- **Spacing, type and density** otherwise sit where Telegram's do (16 text, 12 time,
  72 rows; `docs/telegram/measurements.md`). I would not change them.

## What I am not sure of

- Whether a sideways slide can be driven cleanly from Flutter's predictive back, or
  needs our own transition builder. An Android engineer should try it first.
- Older and cheaper Androids, and three-button navigation, show no back preview.
- Every new number here is a starting point to be tuned on a phone.
