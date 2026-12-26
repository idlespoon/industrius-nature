#!/bin/bash
# Two players on a slow connection: one dodges and swings, the other says what it saw. DELAY is one way, in ms. A minute.
cd "$(dirname "$0")/../.."; R="$(cygpath -m "$PWD")"; O=tests/results/watch; mkdir -p "$O"
G="$LOCALAPPDATA/Godot/4.8/Godot_v4.8-stable_win64_console.exe"; export STEPS_PORT=${PORT:-28694} DELAY=${DELAY:-60}
timeout 110 "$G" --headless --path . -s tests/watch_server.gd -- --server --port $STEPS_PORT --world proving --allow-dev-auth --persist-dir "$R/$O/save_$(date +%s)" --exit-when-empty > "$O/server.log" 2>&1 &
S=$!; for i in $(seq 80); do grep -q "^LISTENING" "$O/server.log" && break; sleep 0.25; done
join() { ROLE=$1 timeout 90 "$G" --headless --path . -s tests/watch_client.gd -- --client --stay --world proving --address 127.0.0.1 --port $((STEPS_PORT + 1)) --character $2 --dev-token dev-$2 > "$O/$1.log" 2>&1; }
join see bravo & A=$!; join act alpha; wait $A; kill $S 2>/dev/null
grep -h "^STEPS" "$O/server.log" "$O/act.log" "$O/see.log"; grep -h "SCRIPT ERROR\|could not" -A2 "$O"/*.log | head -8
