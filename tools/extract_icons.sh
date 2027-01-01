#!/usr/bin/env bash
# The page's icon comes out of the shipped APK, not out of a file someone keeps in step.
# A stale icon is then impossible by construction: the icon records the APK it came from, and the
# publish refuses when that APK is no longer the one being served.
#   tools/extract_icons.sh <path-to.apk> <name>
set -euo pipefail
APK="$1"; NAME="$2"
[ -f "$APK" ] || { echo "FAIL: no apk at $APK" >&2; exit 1; }
TMP=$(mktemp -d); trap 'rm -rf "$TMP"' EXIT
unzip -o -q "$APK" 'res/mipmap-*/icon.png' -d "$TMP" || { echo "FAIL: $APK has no res/mipmap-*/icon.png - this is not an exported Android app" >&2; exit 1; }
BEST=$(ls -S "$TMP"/res/mipmap-*/icon.png | head -1)
cp "$BEST" "assets/icons/$NAME.png"
SIZE=$(stat -c%s "$APK"); SHA=$(sha256sum "$APK" | cut -d' ' -f1)
printf '%s\n%s\n%s\n' "$SHA" "$SIZE" "$(basename "$(dirname "$BEST")")/icon.png" > "assets/icons/$NAME.from"
echo "icon: assets/icons/$NAME.png from $BEST ($(stat -c%s "assets/icons/$NAME.png") B), apk $SIZE B sha256 ${SHA:0:8}..."
