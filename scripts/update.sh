#!/bin/bash
# Alles-in-één: bouwt PitWall, sluit de draaiende versie af,
# installeert in /Applications en start de nieuwe versie.
# Gebruik:  ./scripts/update.sh
set -euo pipefail

cd "$(dirname "$0")/.."
APP_NAME="PitWall"

echo "==> Bouwen..."
./scripts/build.sh

echo "==> Draaiende versie afsluiten (als die er is)..."
osascript -e "tell application \"$APP_NAME\" to quit" 2>/dev/null || true
sleep 1

echo "==> Installeren in /Applications..."
rm -rf "/Applications/$APP_NAME.app"
cp -R "dist/$APP_NAME.app" "/Applications/$APP_NAME.app"

echo "==> Starten..."
open "/Applications/$APP_NAME.app"

echo ""
echo "✅ $APP_NAME is bijgewerkt en gestart vanuit /Applications."
