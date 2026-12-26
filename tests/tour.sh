#!/bin/bash
# Usage: tests/tour.sh <port> <name> [parts] [system]. Runs a galaxy server and one touring client.
cd "$(dirname "$0")/.."; R="$(cygpath -m "$PWD")"; O="tests/results/tour_$2"; mkdir -p "$O"
G="${GODOT:-$LOCALAPPDATA/Godot/4.8/Godot_v4.8-stable_win64_console.exe}"
P="$R/$O/save_$(date +%s)"; [ -n "$SAVE" ] && cp -r "$SAVE" "$P"; rm -f "$O/server.txt"
TOUR_OUT="$R/$O" timeout "${LIMIT:-110}" "$G" --headless --path . ${SERVER:+-s tests/$SERVER.gd} -- --server --port "$1" --world galaxy --allow-dev-auth --persist-dir "$P" --result "$R/$O/server.txt" > "$O/server.log" 2>&1 &
S=$!
for i in $(seq 60); do grep -q LISTENING "$O/server.txt" 2>/dev/null && break; grep -q "Server listening" "$O/server.log" 2>/dev/null && [ $i -gt 12 ] && break; sleep 0.5; done
TOUR_OUT="$R/$O" TOUR="$3" TOUR_SYSTEM="$4" timeout $((${LIMIT:-110} - 12)) "$G" ${HEADLESS_PLAY:+--headless} --path . --resolution ${RES:-1280x720} ${VERB:-} -s tests/${SCRIPT:-space_tour}.gd -- --client --world galaxy --address 127.0.0.1 --port "$1" --character "${WHO:-alpha}" --dev-token "dev-${WHO:-alpha}" --window-x 40 --window-y 40 --result "$R/$O/client.txt" > "$O/client.log" 2>&1
kill $S 2>/dev/null; wait $S 2>/dev/null
grep -E "^(PASS|FAIL|at )" "$O/client.log"
echo "-- client problems"; grep -E "ERROR|WARN" -A2 "$O/client.log" | sort | uniq -c | sort -rn | head -${ERRS:-14}
echo "-- server problems"; grep -E "ERROR|WARN" -A2 "$O/server.log" | sort | uniq -c | sort -rn | head -${ERRS:-14}
