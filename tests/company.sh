#!/bin/bash
# Usage: tests/company.sh <port>. Two players in a group and a crew: one leaves in the middle and comes back, then the server restarts.
cd "$(dirname "$0")/.."; R="$(cygpath -m "$PWD")"; O="tests/results/company"; mkdir -p "$O"
G="${GODOT:-$LOCALAPPDATA/Godot/4.8/Godot_v4.8-stable_win64_console.exe}"; P="$R/$O/save_$(date +%s)"; PORT=$1
server() { # number
	rm -f "$O/server.txt"
	timeout 900 "$G" --headless --path . -s tests/company_server.gd -- --server --port "$PORT" --world galaxy --allow-dev-auth --persist-dir "$P" --result "$R/$O/server.txt" > "$O/server$1.log" 2>&1 & S=$!
	for i in $(seq 120); do [ $i -gt 12 ] && grep -q "Server listening" "$O/server$1.log" && break; sleep 0.5; done
}
client() { # name parts tag [--headless]
	mkdir -p "$O/$3"
	TOUR_OUT="$R/$O/$3" TOUR="$2" timeout 800 "$G" $4 --path . --resolution 960x540 -s tests/company_tour.gd -- --client --world galaxy --address 127.0.0.1 --port "$PORT" --character "$1" --dev-token "dev-$1" --window-x 40 --window-y 40 --result "$R/$O/$3.txt" > "$O/$3.log" 2>&1
}
server 1
client alpha start,lead a1 & A=$!; sleep 5
client bravo follow,mate b1 --headless; sleep 3; client bravo back b2 --headless; wait $A
sleep 5; kill $S 2>/dev/null; wait $S 2>/dev/null
server 2; client alpha later a2
kill $S 2>/dev/null; wait $S 2>/dev/null
for f in a1 b1 b2 a2; do echo "== $f"; grep -E "^(PASS|FAIL|at [^sf])|SCRIPT ERROR" "$O/$f.log" | awk '!s[$0]++' | cut -c1-300; done
grep -hE "SCRIPT ERROR" -A2 "$O"/server?.log | sort | uniq -c | head
