#!/bin/bash
# Uses fake Apple events and synthetic images. No access to the user's Notes.
set -euo pipefail
cd "$(dirname "$0")/.."
WORK=$(mktemp -d)
trap 'rm -rf "$WORK"' EXIT
run_test() {
    swiftc -parse-as-library -target "$(uname -m)-apple-macosx14.0" \
        "Sources/ClipRail/$1.swift" "Tests/$2/main.swift" -o "$WORK/$2"
    "$WORK/$2"
}
run_test AppleNotesBridge AppleNotes
run_test StepExport Steps
