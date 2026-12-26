#!/bin/bash
# Usage: tests/stalls.sh <port>. Needs a window and a quiet PC; results in tests/results/stalls.
cd "$(dirname "$0")/.."; R="$(cygpath -m "$PWD")"; O="${RESULTS:-$R/tests/results}/stalls"; mkdir -p "$O/user"; rm -rf "$O/user"; mkdir -p "$O/user"
G="${GODOT:-$LOCALAPPDATA/Godot/4.8/Godot_v4.8-stable_win64_console.exe}"
began=$(date +%s%N)
APPDATA="$(cygpath -w "$O/user")" ROLE=host NEW_PORT=$1 NEW_OUT="$O" CLASS=${CLASS:-Vanguard} JOIN_WAIT=240 timeout "${LIMIT:-280}" "$G" --path . --resolution ${RES:-1920x1080} -s tests/stalls.gd > "$O/run.log" 2>&1
echo "whole run $(( ($(date +%s%N) - began) / 1000000000 )) s"
grep -E "^(STEP|FAIL|DONE)|freeze|slow ms" "$O/run.log"
grep -E "SCRIPT ERROR" -A2 "$O/run.log" | sort | uniq -c | sort -rn | head
