#!/bin/bash
# CLIENT=moves_client checks dodges, falls and the lock instead.
# How smoothly a player moves on a slow connection, without a window. DELAY is one way, in ms. About 40 seconds.
cd "$(dirname "$0")/../.."; R="$(cygpath -m "$PWD")"; O=tests/results/steps$TAG; mkdir -p "$O"
G="${GODOT:-$LOCALAPPDATA/Godot/4.8/Godot_v4.8-stable_win64_console.exe}"; export ORDERS="$R/$O/orders.txt"; rm -f "$ORDERS"; export CLIENT STEPS_PORT=${PORT:-28698} DELAY=${DELAY:-60}
timeout 110 "$G" --headless --path . -s tests/steps_server.gd -- --server --port $STEPS_PORT --world proving --allow-dev-auth --persist-dir "$R/$O/save_$(date +%s)" --exit-when-empty > "$O/server.log" 2>&1 &
S=$!; for i in $(seq 40); do grep -qi "listening\|server started\|hosting" "$O/server.log" && break; sleep 0.25; done
LOOK="--headless --path . -s tests/watch_client.gd"; [ -n "$FILM" ] && LOOK="--path . --resolution 640x640 --max-fps 30 --audio-driver Dummy -s tests/watch_film.gd"
[ -n "$WATCH" ] && { timeout 105 "$G" $LOOK --  --client --stay --world proving --address 127.0.0.1 --port $STEPS_PORT --character beta --dev-token dev-beta > "$O/watch.log" 2>&1 & W=$!; }
timeout 100 "$G" --headless --path . -s tests/${CLIENT:-steps_client}.gd -- --client --stay --world proving --address 127.0.0.1 --port $((STEPS_PORT + 1)) --character alpha --dev-token dev-alpha > "$O/client.log" 2>&1
kill $S $W 2>/dev/null
grep -h "^STEPS" "$O/server.log" "$O/client.log"; grep -h "SCRIPT ERROR" -A2 "$O/client.log" "$O/server.log" | head -8
[ -n "$WATCH" ] && grep -h "^WATCH\|SCRIPT ERROR" "$O/watch.log"
