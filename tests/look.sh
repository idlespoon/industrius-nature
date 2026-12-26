#!/bin/bash
# Usage: tests/look.sh <name> [views]. Saves pictures of tests/look.gd in tests/results/look/<name>. RES, BURST, MOVE, TIMES pass on.
cd "$(dirname "$0")/.."; R="$(cygpath -m "$PWD")"; O="tests/results/look/$1"; mkdir -p "$O" tests/results/user
G="${GODOT:-$LOCALAPPDATA/Godot/4.8/Godot_v4.8-stable_win64_console.exe}"
T="$(dirname "$PWD")/IN_window_turn_2"
for i in $(seq ${TURN_TRIES:-30}); do mkdir "$T" 2>/dev/null && break; [ $i = ${TURN_TRIES:-30} ] && { echo "no turn: $(cat "$T"/*)"; exit 3; }; sleep 3; done
echo "visuals thread, $(date '+%F %T')" > "$T/visuals.txt"
trap 'rm -f "$T/visuals.txt"; rmdir "$T"' EXIT
APPDATA="$(cygpath -w "$PWD/tests/results/user")" OUT="$R/$O" VIEWS="$2" timeout ${LIMIT:-110} "$G" --path . --resolution ${RES:-1280x720} --position 30,30 -s tests/look.gd > "$O/log.txt" 2>&1
echo "exit $?"; grep -E "^(loaded|time|change)" "$O/log.txt"; grep -E "ERROR" -A2 "$O/log.txt" | sort | uniq -c | sort -rn | head -${ERRS:-8}
