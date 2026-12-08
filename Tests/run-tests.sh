#!/bin/bash
#
# Checks her commands and her lines, so a change to either is caught before a release.
#
#   ./Tests/run-tests.sh
#
# It compiles the parts she speaks with (the command reader, her chatter, her words and the sums)
# together with these checks, and runs them. It needs only the Swift command line tools.
set -euo pipefail
cd "$(dirname "$0")/.."

SOURCES="Cow Pack 🐄"
OUT="$(mktemp -d)/cow-tests"
SDK="$(xcrun --show-sdk-path --sdk macosx)"
TARGET="$(uname -m)-apple-macos14.0"

xcrun swiftc -O -swift-version 5 -sdk "$SDK" -target "$TARGET" \
    -o "$OUT" \
    "$SOURCES/CowCommand.swift" \
    "$SOURCES/CowChatter.swift" \
    "$SOURCES/CowHelper.swift" \
    "$SOURCES/CowStrings.swift" \
    "$SOURCES/CowSettings.swift" \
    "$SOURCES/CowVariant.swift" \
    "$SOURCES/Moo.swift" \
    "$SOURCES/CowModel.swift" \
    "$SOURCES/CowTextures.swift" \
    "$SOURCES/CowWanderer.swift" \
    "$SOURCES/HayBale.swift" \
    "$SOURCES/HayField.swift" \
    Tests/main.swift

"$OUT"
