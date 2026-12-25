#!/bin/bash
# Usage: tests/duo.sh <port>. Two players in one galaxy, then a server restart on the same save.
cd "$(dirname "$0")/.."; R="$(cygpath -m "$PWD")"; O="tests/results/duo"; mkdir -p "$O"
G="${GODOT:-$LOCALAPPDATA/Godot/4.8/Godot_v4.8-stable_win64_console.exe}"; P="$R/$O/save_$(date +%s)"
server() {
	rm -f "$O/server.txt"
	timeout 110 "$G" --headless --path . -- --server --port "$1" --world galaxy --allow-dev-auth --persist-dir "$P" --result "$R/$O/server.txt" > "$O/server$2.log" 2>&1 & S=$!
	for i in $(seq 60); do [ $i -gt 12 ] && grep -q "Server listening" "$O/server$2.log" && break; sleep 0.5; done
}
client() { # name parts tag
	mkdir -p "$O/$3"
	TOUR_OUT="$R/$O/$3" TOUR="$2" timeout 85 "$G" --path . --resolution 960x540 -s tests/space_tour.gd -- --client --world galaxy --address 127.0.0.1 --port "$PORT" --character "$1" --dev-token "dev-$1" --window-x 40 --window-y 40 --result "$R/$O/$3.txt" > "$O/$3.log" 2>&1
}
PORT=$1; server "$1" 1
client alpha host a1 & A=$!; sleep 3; client bravo guest b1 & B=$!; wait $A $B
# Stop the first server the hard way once its autosave is done.
kill $S 2>/dev/null; wait $S 2>/dev/null
server "$1" 2; client alpha again a2
kill $S 2>/dev/null; wait $S 2>/dev/null
for f in a1 b1 a2; do echo "== $f"; grep -E "^(PASS|FAIL|at )|SCRIPT ERROR" "$O/$f.log" | awk '!s[$0]++' | cut -c1-260; done
grep -hE "SCRIPT ERROR" -A2 "$O"/server?.log | sort | uniq -c | head
