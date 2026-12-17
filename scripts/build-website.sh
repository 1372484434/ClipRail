#!/bin/bash
# Package the static demo, the current source snapshot and the Mac download.
set -euo pipefail
cd "$(dirname "$0")/.."
VERSION="$(/usr/libexec/PlistBuddy -c 'Print CFBundleShortVersionString' App/Info.plist)"
DMG="build/ClipRail-$VERSION.dmg"
if [ ! -f "$DMG" ]; then scripts/make-dmg.sh; fi
mkdir -p build/website/files
cp -R website/. build/website/
cp "$DMG" build/website/files/
git archive --format=zip --prefix=ClipRail/ --output="build/website/files/ClipRail-$VERSION-source.zip" HEAD
(cd build/website/files && shasum -a 256 "ClipRail-$VERSION.dmg" "ClipRail-$VERSION-source.zip" > SHA256SUMS.txt)
echo "Built build/website"
