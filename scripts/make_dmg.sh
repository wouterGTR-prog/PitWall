#!/bin/bash
# Maakt een DMG van de gebouwde app, klaar om op GitHub te zetten.
# Gebruik:  ./scripts/make_dmg.sh
set -euo pipefail

cd "$(dirname "$0")/.."
APP_NAME="PitWall"
DIST_DIR="dist"
APP_BUNDLE="$DIST_DIR/$APP_NAME.app"
DMG_PATH="$DIST_DIR/$APP_NAME.dmg"
STAGING="$DIST_DIR/dmg-staging"

if [ ! -d "$APP_BUNDLE" ]; then
    echo "App niet gevonden. Run eerst: ./scripts/build.sh"
    exit 1
fi

echo "==> DMG voorbereiden..."
rm -rf "$STAGING" "$DMG_PATH"
mkdir -p "$STAGING"
cp -R "$APP_BUNDLE" "$STAGING/"
ln -s /Applications "$STAGING/Applications"

echo "==> DMG maken..."
hdiutil create -volname "$APP_NAME" -srcfolder "$STAGING" -ov -format UDZO "$DMG_PATH"
rm -rf "$STAGING"

echo ""
echo "✅ Klaar! DMG staat in: $DMG_PATH"
echo "Upload dit bestand als release asset op GitHub."
