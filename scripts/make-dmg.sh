#!/bin/bash
# Make a local disk image without controlling Finder or publishing anything.
set -euo pipefail
cd "$(dirname "$0")/.."
scripts/build-app.sh release
APP="build/ClipRail.app"
VERSION="$(/usr/libexec/PlistBuddy -c 'Print CFBundleShortVersionString' "$APP/Contents/Info.plist")"
DMG="build/ClipRail-$VERSION.dmg"
WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT
ditto "$APP" "$WORK/ClipRail.app"
ln -s /Applications "$WORK/Applications"
hdiutil create -quiet -ov -srcfolder "$WORK" -volname ClipRail -fs HFS+ -format UDZO "$DMG"
hdiutil verify -quiet "$DMG"
shasum -a 256 "$DMG"
