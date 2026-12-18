#!/bin/bash
# Validate the bundle without starting the app or reading the system clipboard.
set -euo pipefail
cd "$(dirname "$0")/.."
APP="${1:-build/ClipRail.app}"
INFO="$APP/Contents/Info.plist"
RES="$APP/Contents/Resources"
codesign --verify --strict --all-architectures --verbose=2 "$APP"
plutil -lint "$INFO"
for key in CFBundleName CFBundleDisplayName CFBundleExecutable CFBundleIdentifier CFBundleIconFile CFBundleShortVersionString CFBundleVersion NSAppleEventsUsageDescription LSUIElement; do
  if [ "$(plutil -extract "$key" raw "$INFO")" != "$(plutil -extract "$key" raw App/Info.plist)" ]; then
    echo "Unexpected value for $key" >&2
    exit 1
  fi
done
test -x "$APP/Contents/MacOS/ClipRail"
test "$(plutil -extract NSServices.0.NSPortName raw "$INFO")" = ClipRail
codesign -d --entitlements - --xml "$APP" 2>/dev/null | plutil -convert xml1 -o - -- - | grep -A1 '<key>com.apple.security.automation.apple-events</key>' | grep -q '<true/>'
cmp LICENSE "$RES/LICENSE"
cmp App/ClipRail.icns "$RES/ClipRail.icns"
locales=0
for dir in Sources/ClipRail/Resources/*.lproj; do
  loc="$RES/$(basename "$dir")"
  plutil -lint -s "$loc/Localizable.strings" "$loc/ServicesMenu.strings"
  plutil -extract "Quit ClipRail" raw "$loc/Localizable.strings" | grep -q ClipRail
  plutil -extract "Hang on ClipRail" raw "$loc/ServicesMenu.strings" | grep -q ClipRail
  if [ -f "$dir/InfoPlist.strings" ]; then
    for folder in Desktop Documents Downloads; do
      plutil -extract "NS${folder}FolderUsageDescription" raw "$loc/InfoPlist.strings" | grep -q ClipRail
    done
  fi
  locales=$((locales + 1))
done
echo "$APP · $locales localizations · $(lipo -archs "$APP/Contents/MacOS/ClipRail")"
