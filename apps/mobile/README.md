# Sakina mobile (Flutter)

The app for Android and iPhone. `lib/` is the app, `android/` and `ios/` are the
two projects that wrap it. All three are source and are committed: there is
nothing to generate after cloning.

The Flutter version is the one `.claude/hooks/session-start.sh` pins.

```bash
cd apps/mobile
flutter pub get
```

## What has been tried, and what has not

- The Dart code is analyzed and tested (`pnpm test:flutter`).
- Android APKs have been built.
- **Nothing has been run on a phone.** No screen, permission prompt,
  notification or file has been seen working on a real device.
- **Nothing has been built for iPhone.** `ios/` is written and its property
  lists are checked by `test/phone/`, but it has never met Xcode.

## Run it

Without a server, as the trial app:

```bash
flutter run -t lib/main_demo.dart
```

With the backend running (`pnpm infra:up && pnpm dev` at the repo root):

```bash
# Android emulator: 10.0.2.2 is the computer it runs on
flutter run \
  --dart-define=API_URL=http://10.0.2.2:4000 \
  --dart-define=WS_URL=ws://10.0.2.2:4001/ws

# A phone on the same wifi: your computer's address on that network
flutter run \
  --dart-define=API_URL=http://192.168.1.10:4000 \
  --dart-define=WS_URL=ws://192.168.1.10:4001/ws
```

A debug build may use `http` and `ws`. A release build takes only `https` and
`wss`.

Android's own players and web views read
`android/app/src/debug/res/xml/network_security_config.xml`, which allows plain
`http` to `localhost`, `127.0.0.1` and `10.0.2.2` only. So on a real phone, a
video that the server serves over `http` from a `192.168…` address will not
play. `adb reverse tcp:4000 tcp:4000` (and the same for each port in use) with
`localhost` addresses does. Dart's own connections do not read that file.

While `OTP_DEV_MODE=true`, the API returns the sign-in code in its response and
the sign-in screen fills it in. No SMS provider needed.

## Put it on an Android phone

Once per computer, an Android SDK (needs curl, unzip and a JDK, 17 or later).
Read [Google's terms](https://developer.android.com/studio/terms) first:

```bash
tools/android/setup.sh ~/android-sdk --accept-licenses
export ANDROID_HOME=~/android-sdk ANDROID_SDK_ROOT=~/android-sdk
```

Then, from the repository root:

```bash
pnpm build:demo                    # the trial app
pnpm build:demo --check            # the same, then read the APKs back
```

One APK per kind of processor appears in `apps/mobile/build/apk/`. Take
`arm64-v8a`: it suits nearly every phone of recent years. `armeabi-v7a` is for
32-bit phones, and `x86_64` for emulators.

Send the file to the phone and open it (Android asks once to allow installing
from that source), or with USB debugging on: `adb install -r <file>`.

The trial app and the real app have different ids, so they sit side by side.

**A phone accepts an update only when it is signed with the same key.** By
default the trial app is signed with the debug key, which every computer makes
for itself: an APK from another computer installs only after the old one is
removed. To keep one key for the trial app, set `SAKINA_DEMO_KEYSTORE`,
`SAKINA_DEMO_KEYSTORE_PASSWORD`, `SAKINA_DEMO_KEY_ALIAS` and
`SAKINA_DEMO_KEY_PASSWORD`.

## The real app

```bash
API_URL=https://api.example.tj WS_URL=wss://ws.example.tj/ws \
  pnpm build:android --check
```

It needs the two addresses and its signing key, from the environment:

```
SAKINA_KEYSTORE            the keystore file
SAKINA_KEYSTORE_PASSWORD
SAKINA_KEY_ALIAS
SAKINA_KEY_PASSWORD
```

or the same four names as lines in `~/.sakina/key.properties` (another place:
`SAKINA_KEY_PROPERTIES`). Give the keystore's full path. The key is made once,
by the owner, with the JDK's `keytool`, and is never put in the repository.

To try the real app on your own phone before there is a key:

```bash
API_URL=https://… WS_URL=wss://… pnpm build:android --throwaway-key
```

That build is signed with the debug key and **cannot be updated by the real
one**: remove it from the phone before installing the real app.

## Two things that are final after the first upload

**The id.** `tj.sakina.app` is a proposal, not yet the owner's decision, and it
goes with the domain. Nothing has been uploaded to either shop, so it can still
change. It is written in one place per platform:

| | Where |
| --- | --- |
| Android | `sakinaId` in `android/app/build.gradle.kts` |
| iPhone | `SAKINA_ID` in `ios/Flutter/Sakina.xcconfig` |

The Firebase apps and their two files have to carry the same id. The Kotlin
package `tj.sakina` is a separate name and does not have to follow.

**The signing key.** Once people have the real app, an update reaches them only
when signed with the same key. Keep the keystore and its passwords in two safe
places.

## Notifications

`docs/PUSH.md` has the steps. Without `android/app/google-services.json`
(or `ios/Runner/GoogleService-Info.plist`) the app builds and runs, and is never
notified. Neither file is committed. The trial app has no notifications.

## What an iPhone build still needs

On a Mac, with the Apple developer account:

- A team, under Signing & Capabilities.
- The Push Notifications capability (it adds the entitlements file), and an APNs
  key uploaded to Firebase.
- `GoogleService-Info.plist` added to the Runner target in Xcode, not only
  copied into the folder.
- A first build: it resolves the plugins, and writes a `Podfile` for any that
  still come through CocoaPods.
- Apple's report on the first upload, read for a missing purpose sentence:
  plugins can ask for one that our own code does not.

The camera, photo and microphone sentences are in
`ios/Runner/<language>.lproj/InfoPlist.strings`.

## Icons and launch screen

Every size is drawn from the mark by one script. Change the script, not the
pictures:

```bash
node tools/android/make-icons.mjs
```

## Packages that have newer versions

- **firebase_messaging 17.2** (with firebase_core 5) needs Flutter 3.44 or
  later and builds on newer Firebase SDKs, including iOS 13.0.0. Moving: raise
  both in `pubspec.yaml`, build for both platforms, and check a notification on
  a real phone.
- **flutter_local_notifications 23.2** needs compileSdk 37 and Android Gradle
  Plugin 9.1.1, and since 20.0 its methods take named parameters. Moving: raise
  both numbers in `android/`, add platform 37 to `tools/android/setup.sh`, and
  rewrite the calls in `lib/src/push_service.dart` and its test.
- **flutter_secure_storage 11** cannot be resolved together with file_picker 8.
  Moving means moving file_picker first.

## The rule

Widgets never render a network response. What arrives is written to
`LocalStore` first, and the screens read from there. This is what makes the app
instant on a slow link and usable with the radio off, and it only holds if it is
never broken.
