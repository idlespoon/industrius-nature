#!/bin/bash
# Usage: tests/voyage.sh <port> [systems per player] [players]. One server and one or two new players who fly from star to star.
cd "$(dirname "$0")/.."; R="$(cygpath -m "$PWD")"; O="tests/results/voyage"; mkdir -p "$O"
G="${GODOT:-$LOCALAPPDATA/Godot/4.8/Godot_v4.8-stable_win64.exe}"; P="$R/$O/save_$(date +%s)"
"$G" --headless --path . -- --server --port "$1" --world galaxy --allow-dev-auth --dev-cheats --persist-dir "$P" --result "$R/$O/server.txt" > "$O/server.log" 2>&1 & S=$!
for i in $(seq 120); do grep -q "Server listening" "$O/server.log" && break; sleep 0.5; done
W=()
for n in $(seq 0 $((${3:-1} - 1))); do
	who=$([ $n = 0 ] && echo alpha || echo bravo)
	TOUR_OUT="$R/$O" TOUR=voyage VOYAGE="${2:-13}" VOYAGE_HALF=$n timeout "${LIMIT:-3000}" "$G" --headless --path . -s tests/voyage.gd -- --client --world galaxy --address 127.0.0.1 --port "$1" --character $who --dev-token dev-$who --result "$R/$O/$who.txt" > "$O/$who.log" 2>&1 & W+=($!)
done
wait "${W[@]}"; kill $S 2>/dev/null
grep -hE "^(PASS|FAIL|SYSTEM|at start)|SCRIPT ERROR" "$O"/alpha.log "$O"/bravo.log 2>/dev/null
grep -E "SCRIPT ERROR" -A2 "$O/server.log" | sort | uniq -c | head
