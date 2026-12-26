#!/bin/bash
# Usage: tests/camps_walk.sh <port> [parts of camp names, with commas]. A real galaxy server and one client without a window.
cd "$(dirname "$0")/.."; R="$(cygpath -m "$PWD")"; O="tests/results/camps"; mkdir -p "$O"
G="${GODOT:-$LOCALAPPDATA/Godot/4.8/Godot_v4.8-stable_win64_console.exe}"
rm -f "$O/server.txt"
CAMPS="$2" timeout "${LIMIT:-170}" "$G" --headless --path . -s tests/camps_server.gd -- --server --port "$1" --world galaxy --allow-dev-auth --persist-dir "$R/$O/save_$(date +%s)" --result "$R/$O/server.txt" > "$O/server.log" 2>&1 &
S=$!
for i in $(seq 80); do grep -q LISTENING "$O/server.txt" 2>/dev/null && break; sleep 0.5; done
timeout "${LIMIT:-170}" "$G" --headless --path . -s tests/camps_client.gd -- --client --stay --world galaxy --address 127.0.0.1 --port "$1" --character alpha --dev-token dev-alpha > "$O/client.log" 2>&1 &
C=$!
( [ -z "$LATE" ] && exit; for i in $(seq 120); do grep -q "READY FOR SECOND" "$O/server.log" && break; sleep 0.5; done
  timeout 100 "$G" --headless --path . -s tests/camps_client.gd -- --client --stay --world galaxy --address 127.0.0.1 --port "$1" --character bravo --dev-token dev-bravo > "$O/late.log" 2>&1 ) &
L=$!
for i in $(seq "${LIMIT:-170}"); do grep -qE "^CAMPS (OK|FAIL)" "$O/server.log" && break; kill -0 $S 2>/dev/null || break; sleep 1; done
kill $C $S 2>/dev/null; wait 2>/dev/null
grep -E "^(FAIL|NOTE|CAMPS)" "$O/server.log"; echo "passed: $(grep -c ^PASS "$O/server.log")"
[ -z "$LATE" ] || grep "^LATE" "$O/late.log"
grep "^LATE" "$O/client.log" | tail -12 | sed 's/LATE/FIRST/'
[ -z "$LATE" ] || grep -E "ERROR" -A2 "$O/late.log" | grep -v "BUG\|string_name\|^--" | sort | uniq -c | sort -rn | head -6
for side in client server; do echo "-- $side problems"; grep -E "ERROR|WARN" -A2 "$O/$side.log" | grep -v "^--" | sort | uniq -c | sort -rn | head -8; done
