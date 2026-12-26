#!/bin/bash
# Usage: tests/t.sh <test> [more]. Runs run_<test>_tests.gd side by side, each with an empty user folder, and prints what matters.
export CLASS_HOMES="${CLASS_HOMES-all}"
cd "$(dirname "$0")/.."; R="$(cygpath -m "$PWD")"; G="${GODOT:-$LOCALAPPDATA/Godot/4.8/Godot_v4.8-stable_win64_console.exe}"
for t in "$@"; do
  O="tests/results/t_$t"; rm -rf "$O"; mkdir -p "$O/user"
  ( began=$SECONDS; APPDATA="$(cygpath -w "$R/$O/user")" timeout "${LIMIT:-300}" "$G" --headless --path . -s "tests/run_${t}_tests.gd" > "$O/log.txt" 2>&1; code=$?
    echo "== $t: exit $code, $((SECONDS - began)) s"; grep -hE "SCRIPT ERROR|Parse Error|^FAIL|^OK|passed|failed" -A2 "$O/log.txt" | cut -c1-240 | head -${LINES_MAX:-40} ) &
done; wait
