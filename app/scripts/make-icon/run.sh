#!/usr/bin/env bash
# Draws Snuffler's app icon with the app's own Metal renderer and writes app/Resources/AppIcon.icns.
# Re-run after changing his look. Not part of the build.
set -euo pipefail
APP_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT

swiftc -O -swift-version 5 "$APP_DIR/scripts/make-icon/main.swift" \
  "$APP_DIR/Sources/Hangabouts/SnufflerUniforms.swift" "$APP_DIR/Sources/Hangabouts/SnufflerMotion.swift" \
  "$APP_DIR/Sources/Hangabouts/SnufflerView.swift" -o "$WORK/make-icon"
"$WORK/make-icon" "$APP_DIR/Resources/snuffler.metal" "$WORK/icon-1024.png"

SET="$WORK/AppIcon.iconset"
mkdir "$SET"
for s in 16 32 128 256 512; do
  sips -z $s $s "$WORK/icon-1024.png" --out "$SET/icon_${s}x${s}.png" >/dev/null
  sips -z $((s*2)) $((s*2)) "$WORK/icon-1024.png" --out "$SET/icon_${s}x${s}@2x.png" >/dev/null
done
iconutil -c icns "$SET" -o "$APP_DIR/Resources/AppIcon.icns"
cp "$WORK/icon-1024.png" "${1:-/dev/null}" 2>/dev/null || true
echo "Wrote $APP_DIR/Resources/AppIcon.icns"
