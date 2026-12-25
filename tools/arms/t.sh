#!/bin/bash
# Quick run of the combat test, faster than real time.
cd "$(dirname "$0")/../.."; G="$LOCALAPPDATA/Godot/4.8/Godot_v4.8-stable_win64_console.exe"; mkdir -p tests/results/logs
timeout ${T:-90} "$G" --headless --fixed-fps 60 --path . -s res://tests/${1:-run_arms_tests}.gd > tests/results/logs/arms.log 2>&1; echo "exit $?"
grep -cE "^PASS" tests/results/logs/arms.log; grep -E "^FAIL|^OK|SCRIPT ERROR|Parse Error" -A4 tests/results/logs/arms.log | grep -v "^PASS" | head -${N:-60}
