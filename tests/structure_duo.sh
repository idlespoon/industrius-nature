#!/bin/bash
# Usage: tests/structure_duo.sh <port> [window]. Alpha builds structures, bravo visits, then the server restarts on the same save.
# FIRST=captain SECOND=member tests a company hall instead, without the restart.
# PARTS=works AGAIN=works_back runs some parts with one client, and others after a restart on the same save.
# Without "window" both clients run headless and take no pictures.
cd "$(dirname "$0")/.."; R="$(cygpath -m "$PWD")"; O="tests/results/structures"; mkdir -p "$O"
G="${GODOT:-$LOCALAPPDATA/Godot/4.8/Godot_v4.8-stable_win64_console.exe}"; P="${SAVES:-$R/$O}/save_$(date +%s)"; PORT=$1
[ "$2" = window ] && LOOK="--resolution 1280x720" || LOOK="--headless"
server() {
	timeout 280 "$G" --headless --path . -- --server --port "$PORT" --world galaxy --allow-dev-auth --dev-cheats --persist-dir "$P" --result "$R/$O/server.txt" > "$O/server$1.log" 2>&1 & S=$!
	for i in $(seq 90); do grep -q "Server listening" "$O/server$1.log" && break; sleep 0.5; done
}
client() { # name parts tag
	mkdir -p "$O/$3"
	TOUR_OUT="$R/$O/$3" TOUR="$2" timeout 240 "$G" --path . $LOOK -s tests/structure_tour.gd -- --client --world galaxy --address 127.0.0.1 --port "$PORT" --character "$1" --dev-token "dev-$1" --window-x 40 --window-y 40 --result "$R/$O/$3.txt" > "$O/$3.log" 2>&1
}
if [ -n "$PARTS" ]; then
	server 1; client alpha "$PARTS" solo; kill $S 2>/dev/null; wait $S 2>/dev/null; tags=solo
	[ -n "$AGAIN" ] && { server 2; client alpha "$AGAIN" again; kill $S 2>/dev/null; wait $S 2>/dev/null; tags="solo again"; }
else
	server 1; client alpha "${FIRST:-build}" a1 & A=$!; client bravo "${SECOND:-visit}" b1 & B=$!; wait $A $B
	kill $S 2>/dev/null; wait $S 2>/dev/null # the hard way
	tags="a1 b1"
	[ -z "$FIRST" ] && { server 2; client alpha back a2; kill $S 2>/dev/null; wait $S 2>/dev/null; tags="a1 b1 a2"; }
fi
for f in $tags; do echo "== $f"; grep -E "^(PASS|FAIL|at )|SCRIPT ERROR" -A1 "$O/$f.log" | grep -v "^--" | awk '!s[$0]++' | cut -c1-240; done
grep -hE "SCRIPT ERROR" -A3 "$O"/server?.log | sort | uniq -c | head -20
