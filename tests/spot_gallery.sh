#!/bin/bash
# Usage: tests/spot_gallery.sh <site>. Pictures of every quest place on a world, joined into one sheet.
cd "$(dirname "$0")/.."; R="$(cygpath -m "$PWD")"
G="${GODOT:-$LOCALAPPDATA/Godot/4.8/Godot_v4.8-stable_win64_console.exe}"
SITE=$1 OUT="$R/tests/results/spots_$1" timeout 90 "$G" --path . --resolution 960x540 -s tests/spot_gallery.gd > "tests/results/spots_$1.log" 2>&1
grep -E "SCRIPT ERROR|found no floor" -A3 "tests/results/spots_$1.log" | head -20
"$G" --headless --path . -s tools/scifi/montage.gd -- "$R/tests/results/spots_$1.jpg" 4 tests/results/spots_$1/*.jpg > /dev/null 2>&1
