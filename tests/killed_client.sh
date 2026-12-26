#!/bin/bash
# Usage: tests/killed_client.sh <port>. A player's program is ended by force. The same player comes back at once and must get
# the character back; then it is ended again, and the server must notice within 75 s. About three to five minutes.
cd "$(dirname "$0")/.."; R="$(cygpath -m "$PWD")"; O="${2:-$R/tests/results/killed_$1}"; mkdir -p "$O"; rm -f "$O"/*.log
G="${GODOT:-$LOCALAPPDATA/Godot/4.8/Godot_v4.8-stable_win64_console.exe}"; export STILL=0
timeout 560 "$G" --headless --path . -- --server --port "$1" --world "${WORLD:-galaxy}" --allow-dev-auth --persist-dir "$O/save_$(date +%s)" > "$O/server.log" 2>&1 & S=$!
for i in $(seq 120); do grep -q "Server listening" "$O/server.log" && break; sleep 0.5; done
for n in 1 2; do
	began=$(date +%s)
	timeout 240 "$G" --headless --path . -s tests/still_client.gd -- --client --stay --world "${WORLD:-galaxy}" --address 127.0.0.1 --port "$1" --character alpha --dev-token dev-alpha > "$O/client$n.log" 2>&1
	grep "^STILL .*\(ok\|FAIL\|thrown\|gone\)" "$O/client$n.log"
	grep -q "STILL steady" "$O/client$n.log" && echo "STILL ok, run $n in the game, $(( $(date +%s) - began )) s with loading" || echo "STILL FAIL run $n"
done
grep -E "^Spawned|^Peer|^Removed" "$O/server.log"
before=$(grep -c "Removed peer" "$O/server.log"); began=$(date +%s)
for i in $(seq 100); do [ "$(grep -c "Removed peer" "$O/server.log")" -gt "$before" ] && break; sleep 1; done
took=$(( $(date +%s) - began )); [ $took -le 75 ] && echo "STILL ok, a player who is gone is noticed after $took s" || echo "STILL FAIL a player who is gone is not noticed in $took s"
kill $S 2>/dev/null; grep "SCRIPT ERROR" -A2 "$O"/*.log | head -6
