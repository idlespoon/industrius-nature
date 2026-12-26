#!/bin/bash
# Movement gear and companions with a real server and client, a network delay and no window. DELAY is one way, in ms.
cd "$(dirname "$0")/../.."; R="$(cygpath -m "$PWD")"; O=tests/results/gear; mkdir -p "$O"
G="$LOCALAPPDATA/Godot/4.8/Godot_v4.8-stable_win64_console.exe"; export GEAR_PORT=${PORT:-28698} DELAY=${DELAY:-60}
timeout 95 "$G" --headless --path . -s tests/gear_server.gd -- --server --port $GEAR_PORT --world proving --allow-dev-auth --persist-dir "$R/$O/save_$(date +%s)" --exit-when-empty > "$O/server.log" 2>&1 &
S=$!; for i in $(seq 40); do grep -qi "listening\|server started\|hosting" "$O/server.log" && break; sleep 0.25; done
timeout 80 "$G" --headless --path . -s tests/gear_client.gd -- --client --stay --world proving --address 127.0.0.1 --port $((GEAR_PORT + 1)) --character alpha --dev-token dev-alpha > "$O/client.log" 2>&1
kill $S 2>/dev/null
grep -h "^GEAR" "$O/server.log" "$O/client.log"
for side in client server; do echo "-- $side problems"; grep -E "ERROR" -A2 "$O/$side.log" | grep -v "^--" | sort | uniq -c | sort -rn | head -8; done
