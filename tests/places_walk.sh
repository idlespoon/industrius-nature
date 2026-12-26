#!/bin/bash
# Usage: tests/places_walk.sh <port> <site> [routes|doors|people]. A real server and one client that walks the site's places.
cd "$(dirname "$0")/.."; R="$(cygpath -m "$PWD")"; O="tests/results/walk_$2$3"; mkdir -p "$O"
G="${GODOT:-$LOCALAPPDATA/Godot/4.8/Godot_v4.8-stable_win64_console.exe}"; export WALK_OUT="$R/$O" WALK_SITE="$2" TOUR_OUT="$R/$O" TOUR=places WALK_PART="$3"
rm -f "$O"/server.txt "$O"/*.jpg "$O"/goto.txt
timeout $((${LIMIT:-110} + 60)) "$G" --headless --path . -s tests/places_server.gd -- --server --port "$1" --world galaxy --allow-dev-auth --persist-dir "$R/$O/save_$(date +%s)" --result "$R/$O/server.txt" > "$O/server.log" 2>&1 &
S=$!
for i in $(seq 180); do grep -q "LISTENING\|FAIL" "$O/server.txt" 2>/dev/null && break; sleep 0.5; done
grep -q LISTENING "$O/server.txt" || { echo "FAIL the server did not start: $(cat "$O/server.txt" 2>/dev/null)"; kill $S 2>/dev/null; exit 1; }
timeout "${LIMIT:-110}" "$G" --path . --resolution 960x540 ${VERB:-} -s tests/places_walk.gd -- --client --world galaxy --address 127.0.0.1 --port "$1" --character alpha --dev-token dev-alpha --window-x 40 --window-y 40 --result "$R/$O/client.txt" > "$O/client.log" 2>&1
[ $? = 124 ] && echo "FAIL ran out of time after ${LIMIT:-110} s"
kill $S 2>/dev/null; wait $S 2>/dev/null
grep -E "^(PASS|FAIL|at )" "$O/client.log" | awk "!s[\$0]++"
for side in client server; do echo "-- $side problems"; grep -E "ERROR|WARN" -A2 "$O/$side.log" | grep -v "invalid UID\|string_name\|BUG\|backtrace\|^--" | sort | uniq -c | sort -rn | head -10; done
