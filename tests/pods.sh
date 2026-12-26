#!/bin/bash
# Usage: tests/pods.sh <name> <parts>. Runs parts of tests/run_pod_tests.gd with settings of its own; prints what failed.
cd "$(dirname "$0")/.."; O=tests/results/pods_$1; rm -rf $O; mkdir -p $O/appdata
G="${GODOT:-$LOCALAPPDATA/Godot/4.8/Godot_v4.8-stable_win64_console.exe}"; export APPDATA="$(cygpath -w "$PWD/$O/appdata")"
PARTS="$2" timeout "${LIMIT:-400}" "$G" --headless --path . -s tests/run_pod_tests.gd > $O/log.txt 2>&1; echo "exit $?"
grep -vE "BUG: Unref|string_name.cpp" $O/log.txt | grep -E "^(PASS|FAIL|--|OK)|ERROR|   at: " | cut -c1-230
