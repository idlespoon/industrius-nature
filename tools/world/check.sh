#!/bin/bash
# Usage: tools/world/check.sh <site>. Parses the site's script, then runs the checks for that site.
cd "$(dirname "$0")/../.." || exit 1
G="${GODOT:-$LOCALAPPDATA/Godot/4.8/Godot_v4.8-stable_win64_console.exe}"
bad=$(timeout 30 "$G" --headless --path . --check-only --script "res://scenes/places/$1.gd" 2>&1 | grep -E "Parse Error" -A1)
[ -n "$bad" ] && { echo "$bad"; exit 1; }
timeout 55 "$G" --headless --path . --script res://tests/run_places_tests.gd -- "$1" 2>&1 | grep -E "FAIL|OK|SCRIPT|at: [_a-zA-Z]* \(res" | head -40
