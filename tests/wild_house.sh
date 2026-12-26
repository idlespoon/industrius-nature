#!/bin/bash
# Usage: tests/wild_house.sh <port>. Runs tests/wild_house_server.gd and a client that it can cut off.
cd "$(dirname "$0")/.."; R="$(cygpath -m "$PWD")"; O="tests/results/wild_house"; mkdir -p "$O"
G="${GODOT:-$LOCALAPPDATA/Godot/4.8/Godot_v4.8-stable_win64.exe}"
export TOUR=idle
P="${SAVES:-$R/$O}/save_$(date +%s)"
"$G" --headless --path . -s tests/wild_house_server.gd -- --server --port "$1" --world galaxy --allow-dev-auth --persist-dir "$P" --result "$R/$O/server.txt" > "$O/server.log" 2>&1 &
S=$!; C=""; seen=0; end=$((SECONDS + ${LIMIT:-420}))
while kill -0 $S 2>/dev/null && [ $SECONDS -lt $end ]; do
	n=$(grep -c "^CLIENT" "$O/server.log")
	if [ "$n" -gt $seen ]; then
		seen=$((seen + 1)); order=$(grep "^CLIENT" "$O/server.log" | sed -n "${seen}p" | tr -d '\r')
		if [ "$order" = "CLIENT on" ]; then
			"$G" --headless --path . -s tests/space_tour.gd -- --client --world galaxy --address 127.0.0.1 --port "$1" --character alpha --dev-token dev-alpha --result "$R/$O/client.txt" > "$O/client_$seen.log" 2>&1 &
			C=$!
		else
			kill -9 $C 2>/dev/null; wait $C 2>/dev/null
		fi
	fi
	sleep 0.3
done
kill $C $S 2>/dev/null
grep -E "^(PASS|FAIL|DONE|at a server)|Opened|Closed|SCRIPT ERROR|brought back" "$O/server.log"
