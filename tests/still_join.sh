#!/bin/bash
# Usage: tests/still_join.sh <port> [<seconds>]. A client stands still for 90 s while it joins and 90 s once it is in, and must
# stay in the game. About four and a half minutes. For a player whose program was ended by force see killed_client.sh.
cd "$(dirname "$0")/.."; R="$(cygpath -m "$PWD")"; O="$R/tests/results/still_join_$1"; mkdir -p "$O"; rm -f "$O"/*.log
G="${GODOT:-$LOCALAPPDATA/Godot/4.8/Godot_v4.8-stable_win64_console.exe}"; export STILL="${2:-90}"
timeout 580 "$G" --headless --path . -- --server --port "$1" --world "${WORLD:-galaxy}" --allow-dev-auth --persist-dir "$O/save_$(date +%s)" > "$O/server.log" 2>&1 & S=$!
for i in $(seq 120); do grep -q "Server listening" "$O/server.log" && break; sleep 0.5; done
timeout 560 "$G" --headless --path . -s tests/still_client.gd -- --client --stay --world "${WORLD:-galaxy}" --address 127.0.0.1 --port "$1" --character alpha --dev-token dev-alpha > "$O/client.log" 2>&1 & C=$!
for i in $(seq $((STILL * 2 + 200))); do grep -q "STILL steady\|STILL FAIL" "$O/client.log" && break; kill -0 $C 2>/dev/null || break; grep -q "SCRIPT ERROR" "$O/client.log" && break; sleep 1; done
grep "^STILL" "$O/client.log"
kill $C 2>/dev/null
kill $S 2>/dev/null; grep "SCRIPT ERROR" -A2 "$O"/*.log | head -6
