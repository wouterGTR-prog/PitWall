#!/bin/bash
# PitWall build script — werkt met alleen de Command Line Tools (geen Xcode nodig).
# Gebruik:  ./scripts/build.sh
set -euo pipefail

cd "$(dirname "$0")/.."
APP_NAME="PitWall"
BUILD_DIR=".build/release"
DIST_DIR="dist"
APP_BUNDLE="$DIST_DIR/$APP_NAME.app"

echo "==> Controleren of Swift beschikbaar is..."
if ! command -v swift &> /dev/null; then
    echo ""
    echo "Swift is niet gevonden. Installeer eerst de Command Line Tools met:"
    echo ""
    echo "    xcode-select --install"
    echo ""
    echo "Klik in het venster dat verschijnt op 'Installeer' en run dit script daarna opnieuw."
    exit 1
fi

echo "==> Compileren (release build)..."
swift build -c release

echo "==> App bundle samenstellen..."
rm -rf "$APP_BUNDLE"
mkdir -p "$APP_BUNDLE/Contents/MacOS"
mkdir -p "$APP_BUNDLE/Contents/Resources"
cp "$BUILD_DIR/$APP_NAME" "$APP_BUNDLE/Contents/MacOS/$APP_NAME"
cp scripts/Info.plist "$APP_BUNDLE/Contents/Info.plist"

echo "==> Ad-hoc code signing (gratis, geen developer account nodig)..."
codesign --force --deep --sign - "$APP_BUNDLE"

echo ""
echo "✅ Klaar! De app staat in: $APP_BUNDLE"
echo ""
echo "Starten:           open \"$APP_BUNDLE\""
echo "DMG maken:         ./scripts/make_dmg.sh"
