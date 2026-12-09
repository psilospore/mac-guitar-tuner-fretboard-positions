#!/bin/sh
# Build a plain (no Finder-scripting) DMG from the bundled app.
# Usage: scripts/make-dmg.sh [version]
set -eu
cd "$(dirname "$0")/.."
VERSION="${1:-0.1.0}"
APP="src-tauri/target/release/bundle/macos/Tiny Tuner.app"
STAGE="$(mktemp -d)"
OUT="dist-release"
[ -d "$APP" ] || { echo "missing $APP — run 'npm run build' first" >&2; exit 1; }
mkdir -p "$OUT"
cp -R "$APP" "$STAGE/"
ln -s /Applications "$STAGE/Applications"
hdiutil create -volname "Tiny Tuner" -srcfolder "$STAGE" -ov -format UDZO \
  "$OUT/TinyTuner_${VERSION}_aarch64.dmg"
rm -rf "$STAGE"
echo "built $OUT/TinyTuner_${VERSION}_aarch64.dmg"
