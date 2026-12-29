#!/usr/bin/env bash
#
# An Android 9 phone on this computer, without a window.
#
#   tools/android/emulator.sh <sdk folder> [--accept-licenses]
#
# <sdk folder> is the one tools/android/setup.sh made. The first run downloads
# Google's emulator and one system image (about 1 GB). It stays in front until
# it is stopped: Ctrl+C, or `adb emu kill`.
#
# Without hardware acceleration it runs on the processor alone. That shows
# whether the app starts and works. It says nothing about speed, and pictures
# the demo draws itself may come out broken there: their checksum is wrong.
#
#   adb install -r apps/mobile/build/apk/sakina-trial-*-x86_64.apk
#   adb shell am start -n tj.sakina.app.demo/tj.sakina.MainActivity
#   adb exec-out screencap -p > screen.png
#   node tools/android/finger.mjs tap 360 1440
set -euo pipefail

folder="${1:-}"
[ -n "$folder" ] || { echo "usage: tools/android/emulator.sh <sdk folder> [--accept-licenses]" >&2; exit 2; }
folder="$(cd "$folder" && pwd)"
tools="$folder/cmdline-tools/latest/bin"
image="system-images;android-28;default;x86_64"
export ANDROID_HOME="$folder" ANDROID_SDK_ROOT="$folder" ANDROID_AVD_HOME="$folder/avd"

if [ ! -x "$folder/emulator/emulator" ] || [ ! -d "$folder/${image//;//}" ]; then
  if [ "${2:-}" != --accept-licenses ]; then
    echo "To be installed: emulator $image" >&2
    echo "Google's licences come with them. Read them, then run this again with --accept-licenses." >&2
    exit 1
  fi
  "$tools/sdkmanager" --install emulator "$image" < <(yes) > /dev/null
fi

if [ ! -d "$ANDROID_AVD_HOME/sakina28.avd" ]; then
  mkdir -p "$ANDROID_AVD_HOME"
  echo no | "$tools/avdmanager" create avd -n sakina28 -k "$image" > /dev/null
  config="$ANDROID_AVD_HOME/sakina28.avd/config.ini"
  grep -vE '^(hw\.lcd|hw\.ramSize|hw\.cpu\.ncore|disk\.dataPartition)' "$config" > "$config.new"
  printf '%s\n' hw.lcd.width=720 hw.lcd.height=1520 hw.lcd.density=320 \
    hw.ramSize=2048 hw.cpu.ncore=2 disk.dataPartition.size=2G >> "$config.new"
  mv "$config.new" "$config"
fi

acceleration=on
if ! "$folder/emulator/emulator" -accel-check > /dev/null 2>&1; then
  acceleration=off
  export ANDROID_I_WANT_MY_TCG=yes
  echo "No hardware acceleration here: it starts in a few minutes and is slow." >&2
fi
exec "$folder/emulator/emulator" -avd sakina28 -accel "$acceleration" -gpu swiftshader_indirect \
  -no-window -no-audio -no-boot-anim -no-snapshot -no-metrics
