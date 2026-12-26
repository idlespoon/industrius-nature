#!/bin/bash
# Class rounds without a window. Usage: CLASSES=a,b CAMPS=x,y LEVEL=6 TRIES=2 LIMIT=900 PORT=28696 tools/arms/rounds.sh
cd "$(dirname "$0")/../.."; R="$(cygpath -m "$PWD")"; O="tests/results/rounds"; P=${PORT:-28696}; mkdir -p "$O"
G="$LOCALAPPDATA/Godot/4.8/Godot_v4.8-stable_win64_console.exe"
timeout "${LIMIT:-900}" "$G" --headless --path . -s tests/rounds_server.gd -- --server --port "$P" --world galaxy --allow-dev-auth --dev-cheats --persist-dir "$R/$O/save_$(date +%s)" --result "$R/$O/server.txt" > "$O/server.log" 2>&1 &
S=$!; for i in $(seq 120); do grep -q "^LISTENING" "$O/server.log" && break; sleep 0.5; done; sleep 2
timeout "${LIMIT:-900}" "$G" --headless --path . -s tests/camps_client.gd -- --client --stay --world galaxy --address 127.0.0.1 --port "$P" --character alpha --dev-token dev-alpha > "$O/client.log" 2>&1 &
C=$!
for i in $(seq "${LIMIT:-900}"); do grep -q "^ROUNDS DONE" "$O/server.log" && break; kill -0 $S 2>/dev/null || break; kill -0 $C 2>/dev/null || { echo "The player could not join"; break; }; sleep 1; done
kill $C $S 2>/dev/null; wait 2>/dev/null
grep -E "^ROUND" "$O/server.log"; grep -E "SCRIPT ERROR|Parse Error" -A3 "$O/server.log" "$O/client.log" | sort | uniq -c | sort -rn | head -8
