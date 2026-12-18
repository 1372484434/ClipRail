#!/bin/bash
# Builds ClipRail.app into ./build without needing Xcode.
# Usage: scripts/build-app.sh [debug|release]
set -euo pipefail
cd "$(dirname "$0")/.."

CONFIG="${1:-release}"
APP="build/ClipRail.app"

# Builds one architecture and prints the binary's path.
# The Command Line Tools for macOS 27 ship an SDK whose SwiftUI needs a macro
# plugin they do not include. If the default SDK fails, fall back to the
# newest macOS 26 SDK installed alongside it.
build_arch() {
  local triple="$1-apple-macosx14.0"
  if [ -z "${SDKROOT:-}" ] && ! swift build -c "$CONFIG" --triple "$triple" >&2; then
    FALLBACK="$(ls -d /Library/Developer/CommandLineTools/SDKs/MacOSX26*.sdk 2>/dev/null | sort -V | tail -1)"
    if [ -z "$FALLBACK" ]; then exit 1; fi
    echo "Retrying with $FALLBACK" >&2
    export SDKROOT="$FALLBACK"
  fi
  if [ -n "${SDKROOT:-}" ]; then swift build -c "$CONFIG" --triple "$triple" >&2; fi
  cp "$(swift build -c "$CONFIG" --triple "$triple" --show-bin-path)/ClipRail" "$OUT/ClipRail-$1"
}

# A universal binary, so it runs on Apple silicon and on Intel Macs, from
# macOS 14 Sonoma onwards.
OUT="$(mktemp -d)"
trap 'rm -rf "$OUT"' EXIT
build_arch arm64
build_arch x86_64
lipo -create "$OUT/ClipRail-arm64" "$OUT/ClipRail-x86_64" -output "$OUT/ClipRail"
BIN="$OUT/ClipRail"

rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BIN" "$APP/Contents/MacOS/ClipRail"
cp App/Info.plist "$APP/Contents/"
cp App/ClipRail.icns LICENSE "$APP/Contents/Resources/"
cp -R Sources/ClipRail/Resources/*.lproj "$APP/Contents/Resources/"

# Keep local builds ad hoc unless a Developer ID is explicitly supplied.
IDENTITY="${SIGN_IDENTITY:-}"
if [ -n "$IDENTITY" ]; then
  codesign --force --options runtime --timestamp --entitlements App/ClipRail.entitlements --sign "$IDENTITY" "$APP"
  echo "Signed with $IDENTITY"
else
  codesign --force --entitlements App/ClipRail.entitlements --sign - "$APP" >/dev/null
  echo "Signed ad hoc for local use"
fi
echo "Built $APP"
