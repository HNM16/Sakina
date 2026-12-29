# What Flutter gives us for Liquid Glass and Material 3 Expressive

Read on 26 December 2026. "SDK" means Flutter 3.47.2 as installed by the session
hook (`/root/flutter`). Nothing in `apps/mobile` was changed. Nothing was built
for Android, iOS or macOS, and nobody has watched any of this run.

## The way to take

| Part | Take | Lose |
|---|---|---|
| iPhone glass | Draw it in Flutter, on the floating surfaces only, behind one wrapper of our own with three looks: shader, plain blur, solid. `liquid_glass_widgets` pinned to an exact version until Flutter's own widgets ship. | Apple's real material: its lensing, its morphs, the system glass slider and Reduce Transparency arriving by themselves. |
| Mac glass | The same Flutter wrapper inside the window. The menu bar is Flutter's `PlatformMenuBar`, so macOS draws it. | A system sidebar and window toolbar. |
| Android Expressive | Official `material_ui` for what it has; our own widgets for the rest. No third-party M3E kit. No glass, no platform views. | Navigation bar, app bar, button groups, toolbars and text fields are ours to draw until `material_ui` has them. |

Not the native way (real `UITabBar` or `UIVisualEffectView` in a platform view):
it has open jank and VoiceOver bugs (below), needs Swift twice, and our colours,
icons and Tajik labels would have to cross a channel.

## Flutter team and SDK

- The SDK has no Liquid Glass and no Expressive widgets. Cupertino bars are still
  a 10-sigma `BackdropFilter`
  (`packages/flutter/lib/src/cupertino/nav_bar.dart:253`, `bottom_tab_bar.dart:201`).
- Material and Cupertino moved to the `material_ui` and `cupertino_ui` packages.
  Flutter 3.50 (11 November 2026) deprecates the copies inside the SDK
  ([migration guide](https://docs.flutter.dev/release/breaking-changes/material-ui-and-cupertino-ui),
  search excerpt). Latest tag seen with `git ls-remote`: 3.50.4. Our pin: 3.47.2.
- The team says work on official Liquid Glass and Expressive is under way, with
  no date ([blog](https://flutter.dev/blog/decoupling-material-cupertino), search
  excerpt; [#170310](https://github.com/flutter/flutter/issues/170310) and
  [#168813](https://github.com/flutter/flutter/issues/168813) are still open).
- Glass in `cupertino_ui`: the renderer and widgets went to a `liquid_glass`
  branch in October
  ([#13162](https://github.com/flutter/packages/pull/13162),
  [#13163](https://github.com/flutter/packages/pull/13163), reverted and
  re-landed). The shaders reached `main` on 17 and 18 December
  ([#13992](https://github.com/flutter/packages/pull/13992),
  [#13971](https://github.com/flutter/packages/pull/13971)). Nothing loads them
  yet and released 1.1.8 has none
  ([changelog](https://pub.dev/packages/cupertino_ui/changelog)). The branch code
  came from `liquid_glass_widgets` 1.14.0 and `liquid_glass_renderer`.

## Expressive: what `material_ui` 1.14.0 has

From the [changelog](https://pub.dev/packages/material_ui/changelog) and the
package source. Needs Flutter 3.47 or later.

- Has: `IconButton`, the four text-bearing buttons, FAB, `LoadingIndicator`,
  `MaterialShapes` with morphing, `Typography.material2025`, `Springs`.
- Opt in per component theme: `variant: StyleVariant.material3Expressive`.
- `LoadingIndicator`: 48 by 48, shape 38 by 38, a new shape every 650 ms, one
  turn in 4666 ms (`lib/src/loading_indicator.dart`).
- `NavigationBar`, app bar, switch, slider, sheet and menu take no Expressive
  variant yet. Text fields are an
  [open task](https://github.com/flutter/flutter/issues/199315).

Springs (mass 1; stiffness and damping ratio are in
`lib/src/generated/motion_defaults_m3e.g.dart`; overshoot and settling to within
0.5% are computed here):

| Spring | Stiffness | Ratio | Overshoot | Settles |
|---|---|---|---|---|
| standard fast / default / slow, spatial | 1400 / 700 / 300 | 0.9 | 0.1% | 147 / 207 / 316 ms |
| expressive fast, spatial | 800 | 0.6 | 9.4% | 320 ms |
| expressive default / slow, spatial | 380 / 200 | 0.8 | 1.5% | 369 / 509 ms |
| effects default / fast | 1600 / 3800 | 1.0 | 0 | 186 / 121 ms |

`docs/BRAND.md` rule 3 says motion never bounces and there are no springs. The
standard scheme barely overshoots; the expressive one visibly does. Either needs
the owner's yes to change that rule.

## Packages

Versions, dates and licences from the pub.dev API; issues from GitHub the same day.

| Package | Last release | Licence | Open issues on speed or crashes |
|---|---|---|---|
| [liquid_glass_widgets](https://pub.dev/packages/liquid_glass_widgets) | 1.33.0, 24 Dec | MIT | none ([1 open](https://github.com/sdegenaar/liquid_glass_widgets/issues), a feature) |
| [liquid_glass_renderer](https://pub.dev/packages/liquid_glass_renderer) | 1.0.0-dev.3, 27 Nov | Apache-2.0 | [36 open](https://github.com/whynotmake-it/flutter_liquid_glass/issues): Android start-up hang (265), crashes (149, 131). Needs `--enable-flutter-gpu` |
| [liquid_glass_easy](https://pub.dev/packages/liquid_glass_easy) | 5.2.0, 2 Nov | MIT | [7 open](https://github.com/AhmeedGamil/liquid_glass_easy/issues): under 90 fps on a Samsung A17 (35) |
| [cupertino_native_better](https://pub.dev/packages/cupertino_native_better) (native) | 2.26.1, 25 Dec | MIT | [none open](https://github.com/gunumdogdu/cupertino_native_better/issues) |
| [adaptive_platform_ui](https://pub.dev/packages/adaptive_platform_ui) (native) | 1.1.0, 12 Dec | MIT | [13 open](https://github.com/berkaycatak/adaptive_platform_ui/issues); jank closed as not planned ([165](https://github.com/berkaycatak/adaptive_platform_ui/issues/165)) |
| [cupertino_native](https://pub.dev/packages/cupertino_native) (native) | 0.1.1, Sep 2025 | BSD-3 | [11 open](https://github.com/serverpod/cupertino_native/issues), a proof of concept |
| [material_ui](https://pub.dev/packages/material_ui) | 1.14.0, 14 Dec | BSD-3 | not surveyed |
| [material_3_expressive](https://pub.dev/packages/material_3_expressive) | 1.2.5, 14 Dec | MIT | [none open](https://github.com/paadevelopments/material_3_expressive/issues) |
| [m3e_core](https://pub.dev/packages/m3e_core) | 1.1.6, 28 Nov | MIT | [none open](https://github.com/Mudit200408/m3e_core/issues) |
| [m3e_collection](https://pub.dev/packages/m3e_collection) | 0.3.7, Nov 2025 | MIT | stale, not surveyed |

Two things in `liquid_glass_widgets` 1.33.0, read in its source:

- Its "Reduce Transparency" is `MediaQuery.highContrastOf`, which is Increase
  Contrast (`lib/widgets/shared/glass_accessibility_scope.dart:128`).
- `lib/` has 237 `Color(0x` literals, so every surface needs our colours passed in.

## Accessibility: Flutter does not tell us enough

- There is no Reduce Transparency flag at all (SDK
  `bin/cache/pkg/sky_engine/lib/ui/window.dart`, `AccessibilityFeatures`). It
  needs a few lines of Swift on iPhone and on Mac.
- On iOS, Reduce Motion sets `reduceMotion`, never `disableAnimations`
  (`engine/src/flutter/shell/platform/darwin/ios/framework/Source/AccessibilityFeatures.swift`).
- **So the app ignores Reduce Motion on iPhone today.** `SakinaMotion.reduced`
  (`apps/mobile/lib/src/motion.dart:150`) reads only `disableAnimations`. A
  widget test on a scratch copy gave `false` with `reduceMotion` set and `true`
  with `disableAnimations` set.
- The macOS embedder sends no accessibility features: no reduce motion, no
  contrast (no `AccessibilityFeature` anywhere in `shell/platform/darwin/macos`).
- `highContrast` is iOS, and Android 14 or later.

## Cost

| What | Number | Source |
|---|---|---|
| Glass drawn by `liquid_glass_widgets`, iPhone 16 Pro, 120 Hz | about 2 ms raster under bars, 2.7 ms under a glass card list | [the author's own](https://pub.dev/packages/liquid_glass_widgets) |
| Native toolbar and tab bar, iPhone 18 Pro, 120 Hz | late frames 1.1% to 3.5% | [measurement](https://github.com/berkaycatak/adaptive_platform_ui/issues/165) |
| Any platform view on iOS | scroll jank, P2, unfixed; merged threads can no longer be switched off | [#190815](https://github.com/flutter/flutter/issues/190815) |
| Native segmented control in a scrolling list | VoiceOver touch does not reach it | [#194389](https://github.com/flutter/flutter/issues/194389) |
| Impeller on an old Android (Adreno 506), no glass involved | 31 fps against 55 with Skia | [#187009](https://github.com/flutter/flutter/issues/187009) |
| Blur on Impeller OpenGL ES, app in background | about 320 MB kept, 19 MB without blur (3.50.3) | [#199216](https://github.com/flutter/flutter/issues/199216) |

Work, measured on a scratch copy of the app: `dart fix --apply
--code=migrate_design_widgets` made 38 fixes in 35 files; one import in
`l10n.dart` then needed `show GlobalWidgetsLocalizations`; `flutter analyze` was
clean with `material_ui` 1.14.0 and `cupertino_ui` 1.1.8.

## Apple's dates that bind the build

- Uploads need the iOS 26 SDK since 28 April 2026
  ([Apple](https://developer.apple.com/news/upcoming-requirements/?id=04282026a),
  search excerpt).
- Built for iOS 27 or macOS 27, `UIDesignRequiresCompatibility` is ignored
  ([Apple](https://developer.apple.com/documentation/bundleresources/information-property-list/uidesignrequirescompatibility),
  search excerpt).
- Built with the iOS 27 SDK, an app without the scene life cycle does not launch
  ([Apple](https://developer.apple.com/documentation/technotes/tn3187-migrating-to-the-uikit-scene-based-life-cycle),
  search excerpt). The 3.47.2 template already has `SceneDelegate.swift`.
- iOS 27 has a glass slider from ultra clear to fully tinted
  ([Apple](https://www.apple.com/newsroom/2026/06/apple-unveils-next-generation-of-apple-intelligence-siri-ai-and-more/),
  search excerpt). Glass drawn in Flutter will not follow it by itself.
- A VoiceOver scrolling bug on iOS 27 is listed as fixed in 3.50.3
  ([changelog](https://github.com/flutter/flutter/blob/stable/CHANGELOG.md),
  flutter/192774). I saw no 3.47 entry for it.

## macOS from the same code

No platform folders are committed. On a scratch copy, `flutter create
--platforms=macos` worked and every plugin we use has a macOS side:
`pubspec.yaml` resolves for macOS, minimum macOS 12.0 (iOS 15.0). It cannot be built here. What
would fail:

- No network. Neither generated entitlements file has
  `com.apple.security.network.client`, and both turn the sandbox on.
- Notifications. `push_service.dart:73` gives no `macOS:` settings, and
  `flutter_local_notifications` 18.0.1 then throws `ArgumentError`.
- Camera. `image_picker` throws `StateError` for `ImageSource.camera` on macOS
  (`image_picker_macos` 0.2.2+1); the attach sheet offers it.
- Choosing a file needs `com.apple.security.files.user-selected.read-only`
  ([image_picker](https://pub.dev/packages/image_picker#macos-installation)).
- Push also needs the Apple capability and a Firebase plist; neither exists.
- `tool/desktop_harness.dart` is not needed there: `sqflite` supports macOS.

Impeller is on by default on macOS in this SDK
(`FlutterDartProject.mm`, `enableImpeller`).

## Not confirmed

- Battery cost of glass, drawn or native: no source with a number.
- Frame time of glass on an older iPhone, or measured by anyone independent.
- Whether an app can read the iOS 27 glass slider.
- `flutter.dev` and `docs.flutter.dev` did not resolve from this session, so
  what is marked "search excerpt" was not read on the page. Allow them in the
  session's network settings to read them.
