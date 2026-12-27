#!/usr/bin/env bash
#
# The Android SDK this app is built with, put into the folder you name.
#
#   tools/android/setup.sh <folder> [--accept-licenses]
#
# It downloads Google's command line tools, checks the download against the
# sum in Google's own list, and installs what the build asks for. What is
# already there is left alone, so running it again costs nothing. Google's
# licences are accepted only when you say --accept-licenses; read them first:
# https://developer.android.com/studio/terms
#
# Needs curl, unzip and a JDK (17 or later). The versions below follow the
# pinned Flutter (.claude/hooks/session-start.sh): when it moves, run a build
# and see what Gradle asks for.
set -euo pipefail

REPOSITORY="https://dl.google.com/android/repository"
PACKAGES=(
  "platform-tools|platform-tools/adb"
  "platforms;android-36|platforms/android-36/android.jar"
  "build-tools;36.0.0|build-tools/36.0.0/aapt2"
  "ndk;28.2.13676358|ndk/28.2.13676358/source.properties"
  "cmake;3.22.1|cmake/3.22.1/bin/cmake"
)

usage() {
  echo "usage: tools/android/setup.sh <folder> [--accept-licenses]" >&2
  exit 2
}

folder=""
accept=""
for arg in "$@"; do
  case "$arg" in
    --accept-licenses) accept=yes ;;
    -*) usage ;;
    *) [ -z "$folder" ] || usage; folder="$arg" ;;
  esac
done
[ -n "$folder" ] || usage

mkdir -p "$folder"
folder="$(cd "$folder" && pwd)"
manager="$folder/cmdline-tools/latest/bin/sdkmanager"

missing=()
for entry in "${PACKAGES[@]}"; do
  [ -e "$folder/${entry#*|}" ] || missing+=("${entry%|*}")
done

if [ ${#missing[@]} -eq 0 ] && [ -x "$manager" ]; then
  echo "Everything is already in $folder; nothing to do."
else
  if [ -z "$accept" ]; then
    echo "To be installed: command line tools ${missing[*]}" >&2
    echo "Google's licences come with them. Read them, then run this again with --accept-licenses." >&2
    exit 1
  fi

  if [ ! -x "$manager" ]; then
    case "$(uname -s)" in
      Linux) host=linux; arch="" ;;
      Darwin) host=macosx; arch="$([ "$(uname -m)" = arm64 ] && echo aarch64 || echo x64)" ;;
      *) echo "This script knows Linux and macOS." >&2; exit 1 ;;
    esac
    work="$(mktemp -d)"
    trap 'rm -rf "$work"' EXIT
    curl -fsSL --retry 3 "$REPOSITORY/repository2-3.xml" -o "$work/repository.xml"
    # The sum's kind, the sum and the file of the latest command line tools.
    read -r kind sum file < <(awk -v host="$host" -v arch="$arch" '
      /<remotePackage / { wanted = index($0, "path=\"cmdline-tools;latest\"") > 0 }
      !wanted { next }
      /<archive>/ { kind = sum = url = os = cpu = "" }
      /<checksum/ { kind = "sha1"; if (match($0, /type="[^"]*"/)) kind = substr($0, RSTART + 6, RLENGTH - 7)
                    sum = $0; sub(/.*<checksum[^>]*>/, "", sum); sub(/<.*/, "", sum) }
      /<url>/ { url = $0; sub(/.*<url>/, "", url); sub(/<.*/, "", url) }
      /<host-os>/ { os = $0; sub(/.*<host-os>/, "", os); sub(/<.*/, "", os) }
      /<host-arch>/ { cpu = $0; sub(/.*<host-arch>/, "", cpu); sub(/<.*/, "", cpu) }
      /<\/archive>/ && os == host && (cpu == "" || cpu == arch) { print kind, sum, url; exit }
    ' "$work/repository.xml")
    [ -n "${file:-}" ] || { echo "Google's list names no command line tools for this machine." >&2; exit 1; }

    echo "Downloading $file"
    curl -fsSL --retry 3 "$REPOSITORY/$file" -o "$work/tools.zip"
    bits="${kind#sha}"
    bits="${bits#-}"
    if command -v "sha${bits}sum" > /dev/null; then
      got="$("sha${bits}sum" "$work/tools.zip" | cut -d' ' -f1)"
    else
      got="$(shasum -a "$bits" "$work/tools.zip" | cut -d' ' -f1)"
    fi
    if [ "$got" != "$sum" ]; then
      echo "The download does not match Google's $kind sum. Nothing was installed." >&2
      exit 1
    fi
    echo "Checked against Google's $kind sum."
    unzip -q "$work/tools.zip" -d "$work/unpacked"
    mkdir -p "$folder/cmdline-tools"
    rm -rf "$folder/cmdline-tools/latest"
    mv "$work/unpacked/cmdline-tools" "$folder/cmdline-tools/latest"
  fi

  # `yes` ends when the manager stops reading, which pipefail would call a failure.
  set +o pipefail
  yes | "$manager" --sdk_root="$folder" --licenses > /dev/null
  set -o pipefail
  if [ ${#missing[@]} -gt 0 ]; then
    echo "Installing ${missing[*]}"
    "$manager" --sdk_root="$folder" "${missing[@]}" < /dev/null > /dev/null
  fi
  for entry in "${PACKAGES[@]}"; do
    [ -e "$folder/${entry#*|}" ] || { echo "${entry%|*} did not arrive." >&2; exit 1; }
  done
  echo "The SDK is in $folder."
fi

echo
echo "Set these two before building:"
echo "  export ANDROID_HOME=\"$folder\""
echo "  export ANDROID_SDK_ROOT=\"$folder\""
