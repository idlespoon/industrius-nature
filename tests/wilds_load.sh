#!/bin/bash
# Usage: tests/wilds_load.sh <port>. Server work with two uncharted worlds open, see tests/wilds_load.gd.
cd "$(dirname "$0")/.."; R="$(cygpath -m "$PWD")"; O="$(cygpath -m "${TEMP:-/tmp}")/voidstead_wilds_load"; mkdir -p "$O" # not on the slow disk of the project: a log line would hold the server up
G="${GODOT:-$LOCALAPPDATA/Godot/4.8/Godot_v4.8-stable_win64.exe}"
WILD_TIMES=1 "$G" --headless --path . -s tests/wilds_load.gd -- --server --port "$1" --world galaxy --allow-dev-auth --persist-dir "$O/save_$(date +%s)" --result "$O/server.txt" > "$O/server.log" 2>&1 &
S=$!; sleep 12; C=""
for who in alpha bravo; do
	TOUR=idle "$G" --headless --path . -s tests/space_tour.gd -- --client --world galaxy --address 127.0.0.1 --port "$1" --character $who --dev-token dev-$who --result "$O/$who.txt" > "$O/$who.log" 2>&1 &
	C="$C $!"
done
end=$((SECONDS + 260))
while kill -0 $S 2>/dev/null && [ $SECONDS -lt $end ]; do sleep 1; done
kill $C $S 2>/dev/null
grep -E "^LOAD|SCRIPT ERROR|Opened|long step" "$O/server.log"
