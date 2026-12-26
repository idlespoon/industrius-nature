#!/bin/bash
# Usage: tests/join_halts.sh <port> [<folder for logs and saves>]. Starts a server and lets three players join one after the
# other, then prints how long the server stood still, and whether the computer itself was held up. Two to four minutes.
# Put the folder on a quick disk: the logs and saves would otherwise wait for the slow one. VERBOSE=1 lists every file read, SAVE=<folder> keeps the saves for a second run.
cd "$(dirname "$0")/.."; R="$(cygpath -m "$PWD")"; O="${2:-$R/tests/results/join_halts}"; mkdir -p "$O"; rm -f "$O"/*.log
G="${GODOT:-$LOCALAPPDATA/Godot/4.8/Godot_v4.8-stable_win64_console.exe}"
timeout 400 "$G" --headless --path . -s tests/pc_halts.gd > "$O/pc.log" 2>&1 & C=$!
timeout 400 "$G" ${VERBOSE:+--verbose} --headless --path . -s tests/join_halts.gd -- --server --port "$1" --world galaxy --allow-dev-auth --persist-dir "${SAVE:-$O/save_$(date +%s)}" > "$O/server.log" 2>&1 &
S=$!
for i in $(seq 150); do grep -q "Server listening" "$O/server.log" && break; sleep 1; done; sleep "${FIRST:-20}"
for who in alpha bravo carol; do
	TOUR=idle timeout 300 "$G" --headless --path . -s tests/space_tour.gd -- --client --world galaxy --address 127.0.0.1 --port "$1" --character $who --dev-token dev-$who --result "$O/$who.txt" > "$O/$who.log" 2>&1 &
	C="$C $!"
	for i in $(seq 90); do grep -q "as character $who" "$O/server.log" && break; sleep 1; done; sleep "${WAIT:-10}"
done
for i in $(seq 20); do kill -0 $S 2>/dev/null || break; sleep 1; done
kill $C $S 2>/dev/null
grep -E "^JOIN|^STEP|^Spawned|SCRIPT ERROR|istening" "$O/server.log"; grep held "$O/pc.log"
