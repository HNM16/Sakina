# Sakina mobile (Flutter)

The app for Android and iPhone. `android/` and `ios/` are source and committed:
there is nothing to generate after cloning. The Flutter version is the one
`.claude/hooks/session-start.sh` pins.

## How it is put together

- `lib/main.dart` starts the real app with the two addresses it was built with.
  `lib/main_demo.dart` starts the trial app: the same screens over an invented
  server inside the phone (`lib/src/demo/`). The real build holds none of it.
- `ApiClient` asks the server and `SocketClient` listens to it.
  `ChatRepository` writes what arrives into `LocalStore` (SQLite), and the
  screens read from there. A message is stored first and sent when it can be.
  **Widgets never render a network response**: this is what keeps the app quick
  on a slow link and usable with none.
- `Session` holds who is signed in, `TokenVault` keeps the sign-in in the
  phone's key store, and `Phone` asks Android and iOS the few things Flutter
  does not know.
- `lib/src/ui/` is shared. Each section under `ui/sections/` stands alone. Chats
  and Profile are open; Calls and Explore are in the code and on no tab bar.
- Colour is in `theme.dart` and `ui/themes/`, movement in `motion.dart`, words in
  `l10n*.dart`. `l10n_screens.dart` is made from the prototype by
  `pnpm words:take`: change the words there, not here.

## Run and build

In `apps/mobile`:

```bash
flutter run -t lib/main_demo.dart   # the trial app, no server
flutter run                         # an Android emulator, with the server on this
                                    # computer: pnpm infra:up && pnpm dev at the root
```

For a phone add `--dart-define=API_URL=http://<computer>:4000` and
`--dart-define=WS_URL=ws://<computer>:4001/ws`. A release takes only `https` and
`wss`.

An APK needs an Android SDK, once per computer (first read
[Google's terms](https://developer.android.com/studio/terms)). From the root:

```bash
tools/android/setup.sh ~/android-sdk --accept-licenses
export ANDROID_HOME=~/android-sdk ANDROID_SDK_ROOT=~/android-sdk
pnpm build:demo --check
API_URL=https://… WS_URL=wss://… pnpm build:android --check   # --bundle for Google Play
```

`SHOP_URL=https://…` is the app's own page in a shop. With it, the page for a
version that is too old has a button that opens it.

The files appear in `apps/mobile/build/apk/`; `arm64-v8a` suits nearly every
phone. The real app is signed with the key named by `SAKINA_KEYSTORE`,
`SAKINA_KEYSTORE_PASSWORD`, `SAKINA_KEY_ALIAS` and `SAKINA_KEY_PASSWORD`, from
the environment or `~/.sakina/key.properties`. Before there is one,
`--throwaway-key` signs with this computer's debug key. So is the trial app,
unless the same four names with `SAKINA_DEMO_` give it a key of its own. A phone
takes an update only from the same key; otherwise remove the old app first.

**Final after the first upload to a shop:** that key, and the id `tj.sakina.app`
(`android/app/build.gradle.kts`, `ios/Flutter/Sakina.xcconfig`), which the owner
has still to decide.

Without the Firebase files the app runs and is never notified: `docs/PUSH.md`.

## What "checked" means here

- `pnpm test:flutter` analyzes the code. `pnpm test:widgets` runs the tests on a
  computer, with no phone, real network, camera or player.
- `SAKINA_PICTURES=/some/folder flutter test test/look/tour` goes through every
  screen in every state that can be reached and writes a picture of each on
  seven phones, 320 to 834 wide. `SAKINA_PHONE=android-day` takes one of them
  (`test/look/tour/phones.dart`). Without a folder it takes no pictures and
  checks what it passes on the narrowest two, in Tajik with large letters.
- `pnpm test:l10n`, `test:motion`, `test:boundaries`, `test:design` and
  `test:devices` read the source and compare it with the rules.
- `--check` reads a finished Android build back: its id, names, version,
  permissions and native code. It does not start the app.
- `tools/android/emulator.sh <sdk>` starts an Android 9 phone on this computer,
  and `tools/android/finger.mjs` touches it. On 28 December 2026 the trial
  app was used in it: signing in with a code and with an invitation, writing,
  sending again what did not leave, a photo and a file from the phone, a voice
  message played and one recorded with a silent microphone, the microphone and
  the camera refused and then allowed, a group made and people added, somebody
  blocked, storage, the three languages, text size and the night theme, a
  notification that opens its chat, turning the phone, signing out, and opening
  it again. Not tried there: taking a photo, reading a QR code from another
  screen, a voice that somebody hears, a slow or lost connection. It says
  nothing about speed.

The trial app counts its own frames: a small button with three bars, in the bar
of the tabs, opens a page that shows, for five movements, the frames a second,
the frames missed and the longest pause (`lib/src/demo/frame_counter.dart`). Only the numbers of a real phone count.

## What has never been tried

- **A real phone.** No screen, permission, notification or frame time has been
  seen on one.
- **An iPhone build.** `ios/` has never met Xcode. It needs a Mac, a team, the
  Push Notifications capability, `GoogleService-Info.plist` added to the Runner
  target, and a first build that writes the `Podfile`.
