#!/bin/bash
# Usage: tests/join_halts.sh <port>. Starts a server and lets three players join one after the other, then prints how long
# the server stood still each time, and whether the computer itself was held up. WAIT is the time between them. About 100 seconds.
cd "$(dirname "$0")/.."; R="$(cygpath -m "$PWD")"; O="tests/results/join_halts"; mkdir -p "$O"; rm -f "$O"/*.log
G="${GODOT:-$LOCALAPPDATA/Godot/4.8/Godot_v4.8-stable_win64_console.exe}"
stamp() { echo "JOIN $1 at $(($(date +%s) % 10000))"; }
timeout 115 "$G" --headless --path . -s tests/pc_halts.gd > "$O/pc.log" 2>&1 & C=$!
timeout 115 "$G" --headless --path . -s tests/join_halts.gd -- --server --port "$1" --world galaxy --allow-dev-auth --persist-dir "$R/$O/save_$(date +%s)" > "$O/server.log" 2>&1 &
S=$!; sleep "${FIRST:-28}"
for who in alpha bravo carol; do
	stamp "$who starts" >> "$O/server.log"
	TOUR=idle timeout 80 "$G" --headless --path . -s tests/space_tour.gd -- --client --world galaxy --address 127.0.0.1 --port "$1" --character $who --dev-token dev-$who --result "$R/$O/$who.txt" > "$O/$who.log" 2>&1 &
	C="$C $!"; sleep "${WAIT:-25}"
done
kill $C $S 2>/dev/null
grep -E "^JOIN|^STEP|^Spawned|SCRIPT ERROR|istening" "$O/server.log"; cat "$O/pc.log" | grep held
