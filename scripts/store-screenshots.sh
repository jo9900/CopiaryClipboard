#!/bin/bash
# Renders every App Store screenshot from docs/store. The Debug app draws its own view with
# sample clips, so the desktop, other windows, and the real clipboard are never captured.
# Usage: scripts/store-screenshots.sh [locale...]
set -euo pipefail
cd "$(dirname "$0")/.."
app="${COPIARY_APP:-build/Build/Products/Debug/Copiary Clipboard.app/Contents/MacOS/Copiary Clipboard}"
output=docs/screenshots/store
work=build/store
# No system accent has this number, so this process alone falls back to the app's own accent color.
app_accent=99
mkdir -p "$work"
swiftc scripts/store-screenshot.swift -o "$work/compose"
if [ $# -eq 0 ]; then
  for file in docs/store/*.json; do set -- "$@" "$(basename "$file" .json)"; done
fi
for locale in "$@"; do
  listing="docs/store/$locale.json"
  language=$(plutil -extract ui raw "$listing")
  mkdir -p "$output/$locale"
  number=0
  for scene in 1:light search:light detail:dark; do
    mode=${scene%%:*}
    appearance=${scene##*:}
    panel="$work/$locale-$mode.png"
    # The app writes nothing if another window takes the focus, so try again.
    for _ in 1 2 3; do
      CLIPNEST_CAPTURE=1 CLIPNEST_PREVIEW="$mode" CLIPNEST_PREVIEW_APPEARANCE="$appearance" \
        CLIPNEST_PREVIEW_LISTING="$(cat "$listing")" "$app" -AppleLanguages "($language)" -AppleAccentColor "$app_accent" \
        >"$panel" 2>"$work/app.log"
      [ -s "$panel" ] && break
    done
    [ -s "$panel" ] || { echo "No image for $locale $mode" >&2; exit 1; }
    "$work/compose" "$listing" "$number" "$panel" "$output/$locale/$((number + 1)).png"
    number=$((number + 1))
  done
  echo "$locale"
done
