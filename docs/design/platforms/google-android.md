# Android: what Google ships now, for Sakina

Read on **26 December 2026**. Own words throughout. "Ours" marks a recommendation or a
calculation, not something a source says. Numbers marked *lib* come from Google's own
library files on Google Maven:
[Compose Material 3 1.5.0][m3], [Material for Views 1.14.0][mdc],
[Flutter `material_ui` 1.14.0][fl].

## Versions

- Android 17 came out on 16 June 2026 ([blog][a17]; seen as a search summary).
- Compose Material 3 1.5.0 is stable (18 November 2026); button groups and floating
  toolbar became stable in its alphas; **loading indicator and Material shapes are still
  experimental** ([release notes][rel]).
- Google Play: since 31 August 2026 new apps and updates target Android 16 (API 36);
  extension to 1 November ([Play help][play]; search summary).
- **Flutter is behind.** `material_ui` 1.14.0 (14 December 2026) has an Expressive variant
  "under development" for buttons, icon buttons, FAB, plus loading indicator, springs and
  type. I found no short navigation bar, toolbars, button group, split button or FAB menu in
  its files ([package][fl]). Sakina imports `flutter/material.dart`, not this package, and
  the repo pins Flutter 3.47.2, whose default minimum is API 24 (Android 7).

## Sizes (*lib*, dp)

| Part | Size | Sakina prototype now |
| --- | --- | --- |
| Short navigation bar | 64 high (tall one 80); icon 24; active pill 56 x 32; icon to label 4; label 12 medium | tab bar 60 |
| Small app bar | 64 high; title 22; side padding 4 | 56 |
| Medium / large flexible app bar | 112 (136 with subtitle) / 120 (152) | none |
| Docked toolbar (replaces bottom app bar) | 64 high, side padding 16, square | |
| Floating toolbar | 64 high, pill, 16 from edges | |
| FAB / medium / large | 56, corner 16 / 80, corner 20 / 96, corner 28; icons 24/28/32 | 56, corner 14 |
| FAB menu | rows 56 high, pill, 4 apart, padding 24; close button 56; gap 8 | |
| Button group | 40 high, 12 apart; pressed button grows 15% | |
| Connected group | 40 high, 2 apart; inner corner 8, pressed 4, selected fully round | |
| Loading indicator | 48 circle, 38 shape; new shape every 650 ms, full turn 4666 ms | |
| Corner scale | 4, 8, 12, 16, 20, 28, 32, 48, full | |

The floating toolbar must not become a floating tab bar: `DIRECTION.md` rules that out.

Emphasised type keeps the size and raises the weight: body and headline regular to medium;
title medium/small and labels medium to bold; title large regular to medium (*lib*).

## Springs (*lib*, both libraries agree)

Damping / stiffness. Time to settle within 1% and overshoot are **ours**, computed.

| Spring | Expressive | Standard |
| --- | --- | --- |
| fast spatial | 0.6/800: 220 ms, **9%** | 0.9/1400: 140 ms, 0.1% |
| default spatial | 0.8/380: 325 ms, 1.5% | 0.9/700: 195 ms, 0.1% |
| slow spatial | 0.8/200: 450 ms, 1.5% | 0.9/300: 300 ms, 0.1% |
| effects (colour, fade) fast/default/slow | 1.0 at 3800/1600/800: 110/165/235 ms, none | same |

**Ours:** take the *standard* set. It is Google's, and it does not bounce, which brand rule
3 and `docs/MOTION.md` rule out.

## System behaviour

- **Edge to edge:** enforced when targeting 35 on Android 15; no opt-out when targeting 36
  on Android 16 ([16][b16]). Draw under the bars, pad by insets, no drag targets inside
  gesture areas; with 3-button navigation a scrim is needed where content runs behind the
  buttons ([design][e2e]).
- **Predictive back:** on by default when targeting 36 on Android 16; `onBackPressed` is no
  longer called ([16][b16]). Long press of the back button previews too ([16 all][b16a]).
  System animations show from Android 15; 13 and 14 need a developer option ([guide][pb]).
  In-app numbers ([design][pbd]): leaving page 100 to 90%, arriving 110 to 100%, cross-fade
  at 35% progress; a detached surface shifts at most (width/20 - 8) dp (10 at 360 wide),
  keeps 8 dp margin, progress eased `cubic-bezier(0,0,0,1)`.
- **For us:** the system back swipe owns the screen edges. Swipe-to-reply, swipe-to-archive
  and our 20 px back drag must be tested against it.
- **Large screens:** from 600 dp, orientation and resize locks are ignored ([17][b17]).
- **Memory:** Android 17 caps app memory by the phone's total RAM; no figures on the page
  ([17 all][b17a]).

## Notifications

- Use `MessagingStyle`; from Android 11 a conversation also needs a long-lived sharing
  shortcut to get the conversation section; avatar 104 dp ([conversations][conv]).
- At most 3 actions; inline reply; keep it after a reply; title up to 30 characters, text
  up to 40 (size on Tajik); private lock-screen version such as a message count; channels
  required from Android 8; group several ([design][ntf]).
- Permission is asked from Android 13 ([design][ntf]).
- Bubbles need a conversation from Android 11 ([bubbles][bub]).
- Android 17's new colour meanings are for Live Updates, not chat ([features][f17]).

## Themed icon and dynamic colour

- Adaptive icon layers 108 dp, mark 48 to 66 dp. Add a `monochrome` layer: users can theme
  icons from Android 13, and from 16 QPR2 Android tints apps that lack one by itself
  ([icons][icon]). **Ours:** ship a monochrome chorkhona.
- Dynamic colour exists from Android 12 and takes its colours from the wallpaper
  ([views][dyn]). Google asks for a static fallback, lets an app keep its brand colours,
  and says to have one primary source, dynamic **or** custom ([themes][thm],
  [colour][col], [views][dyn]). **Ours: do not use it.** `BRAND.md` and the five sets win,
  and Android 8 to 11 could not show it anyway.

## Android 8 to 12, and 3 GB

| Works on 8 to 12 (drawn by the app) | Needs a newer system |
| --- | --- |
| sizes, corners, type, springs, button groups, FAB | dynamic colour 12 |
| notification channels, inline reply | notification permission 13 |
| conversation section and bubbles (11 and 12) | themed icon 13 (automatic: 16 QPR2) |
| edge to edge, if the app does it itself | predictive back system animation 15 |

- Google's Go edition guidance: app under 40 MB installed, memory (PSS) under 90 MB, start
  under 5 s ([capacity][cap]; the text is written for 1 GB phones). On weak, low-density phones reduce or drop heavy animation
  (same page). Detect with `ActivityManager.isLowRamDevice()`.
- Go minimum RAM rose to 2 GB with Android 13 (table stops there). Go switches off
  picture-in-picture and launcher shortcuts by default ([Go][go]). **Ours, inferred: the
  conversation section and bubbles may be missing on a Go phone, so a plain notification
  must be complete.**
- When animators are off (developer scale 0 or battery saver), Android reports it
  ([ValueAnimator][va]; search summary).

**Ours, leave out on slow phones (and by default in the prototype):** any blur; the morphing
loading indicator (keep `ЧАРХ` and `НАФАС`, which also keeps one meaning per motion);
shape morphing on list rows; overshooting springs; a FAB menu with staggered rows; custom
predictive-back transforms (keep the slide, let the system animate leaving the app).

## What cheap phones ship

- Redmi A5: Android 15 **Go edition** ([Xiaomi][a5]; search summary). Listed as 3/64 by
  [Alif Shop][alif] in Dushanbe (search summary).
- Tecno Spark Go 2: Android 15 ([Tecno][tec]; search summary).
- Galaxy A07, 4/64 and up, is sold in Dushanbe ([Kontakt][kon]; search summary).
- Tajikistan, StatCounter, October 2026: Android 16 about 28%, 13 16%, 14 15%, 15 14%,
  12 9%, 11 8% ([StatCounter][sc]). Search summary only, page not opened, and its pages
  disagree (August mobile put 13 first and 12 or older near 40%). Treat as rough.

## Could not confirm

- `blog.google` and `design.google` are outside this session's allowed domains, so Google's
  announcement and research were not read; they must be allowed in the session's network
  settings to read them. I did not try `m3.material.io` after that. The often repeated
  "found four times faster" claim is therefore unchecked.
- Go RAM rules for Android 14 to 17, and whether every 2 or 3 GB phone must run Go.
- Android version of the Galaxy A07 4G; what local shops sell most.
- Any Google benchmark of Expressive on cheap phones.
- How much blur Android 16 and 17 system screens use (our app uses none either way).
  Google's platform note only warns that weak GPUs drop frames with window blur
  ([AOSP][blur]; search summary).
- Nothing here was run on a phone.

[m3]: https://dl.google.com/dl/android/maven2/androidx/compose/material3/material3-android/1.5.0/material3-android-1.5.0-sources.jar
[mdc]: https://dl.google.com/dl/android/maven2/com/google/android/material/material/1.14.0/material-1.14.0.aar
[fl]: https://pub.dev/packages/material_ui
[a17]: https://developer.android.com/blog/posts/android-17-is-here
[rel]: https://developer.android.com/jetpack/androidx/releases/compose-material3
[play]: https://support.google.com/googleplay/android-developer/answer/11926878
[b16]: https://developer.android.com/about/versions/16/behavior-changes-16
[b16a]: https://developer.android.com/about/versions/16/behavior-changes-all
[b17]: https://developer.android.com/about/versions/17/behavior-changes-17
[b17a]: https://developer.android.com/about/versions/17/behavior-changes-all
[f17]: https://developer.android.com/about/versions/17/features
[e2e]: https://developer.android.com/design/ui/mobile/guides/layout-and-content/edge-to-edge
[pb]: https://developer.android.com/guide/navigation/custom-back/predictive-back-gesture
[pbd]: https://developer.android.com/design/ui/mobile/guides/patterns/predictive-back
[conv]: https://developer.android.com/develop/ui/views/notifications/conversations
[ntf]: https://developer.android.com/design/ui/mobile/guides/home-screen/notifications
[bub]: https://developer.android.com/develop/ui/views/notifications/bubbles
[icon]: https://developer.android.com/develop/ui/views/launch/icon_design_adaptive
[dyn]: https://developer.android.com/develop/ui/views/theming/dynamic-colors
[thm]: https://developer.android.com/design/ui/mobile/guides/styles/themes
[col]: https://developer.android.com/design/ui/mobile/guides/styles/color
[cap]: https://developer.android.com/docs/quality-guidelines/build-for-billions/device-capacity
[go]: https://developer.android.com/guide/topics/androidgo
[va]: https://developer.android.com/reference/android/animation/ValueAnimator
[a5]: https://www.mi.com/global/product/redmi-a5/specs/
[alif]: https://alifshop.tj/category/smartfony
[tec]: https://www.tecno-mobile.com/pak/phones/tech-specs/techspecs/spark-go-2/
[kon]: https://kontakt.tj/catalog?category=smartfony
[sc]: https://gs.statcounter.com/android-version-market-share/mobile-tablet/tajikistan
[blur]: https://source.android.com/docs/core/display/window-blurs
