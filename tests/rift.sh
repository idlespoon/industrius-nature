#!/bin/bash
# Usage: tests/rift.sh <port>. Two players in one rift, without windows: one drops out and comes back, then the server restarts.
cd "$(dirname "$0")/.."; R="$(cygpath -m "$PWD")"; O="tests/results/rift"; mkdir -p "$O"; rm -f "$O"/*.log
G="${GODOT:-$LOCALAPPDATA/Godot/4.8/Godot_v4.8-stable_win64_console.exe}"; P="$R/$O/save_$(date +%s)"; PORT=$1
export HEADLESS_PLAY=1 CELLS=900
server() { # number
	rm -f "$O/server.txt"
	timeout 1100 "$G" --headless --path . -s tests/company_server.gd -- --server --port "$PORT" --world galaxy --allow-dev-auth --persist-dir "$P" --result "$R/$O/server.txt" > "$O/server$1.log" 2>&1 & S=$!
	for i in $(seq 120); do [ $i -gt 12 ] && grep -q "Server listening" "$O/server$1.log" && break; sleep 0.5; done
}
client() { # name parts tag
	mkdir -p "$O/$3"
	TOUR_OUT="$R/$O/$3" TOUR="$2" timeout 900 "$G" --headless --path . -s tests/rift_tour.gd -- --client --world galaxy --address 127.0.0.1 --port "$PORT" --character "$1" --dev-token "dev-$1" --result "$R/$O/$3.txt" > "$O/$3.log" 2>&1
}
RIFT=${RIFT:-0} DOORSTEP=1 server 1
client alpha first a1 & A=$!; sleep 4
client bravo second b1; sleep 3; client bravo again b2; wait $A
sleep 2; kill $S 2>/dev/null; wait $S 2>/dev/null
server 2; client alpha restarted a2
kill $S 2>/dev/null; wait $S 2>/dev/null
for f in a1 b1 b2 a2; do echo "== $f"; grep -E "^(PASS|FAIL|at [^f])|SCRIPT ERROR" "$O/$f.log" | awk '!s[$0]++' | cut -c1-260; done
grep -hE "SCRIPT ERROR" -A2 "$O"/*.log | sort | uniq -c | head
