#!/bin/bash
# Usage: STEP=class|back|again CLASS=<id> tests/own_copy.sh <port>. The same two commands as Play_Galaxy.ps1, with own saves.
cd "$(dirname "$0")/.."; R="$(cygpath -m "$PWD")"; O="$R/tests/results/own_copy"; mkdir -p "$O/persist" "$O/appdata"
G="$LOCALAPPDATA/Godot/4.8/Godot_v4.8-stable_win64_console.exe"; export APPDATA="$(cygpath -w "$O/appdata")"
"$G" --headless --path "$R" -- --server --world galaxy --dev-cheats --port $1 --persist-dir "$O/persist" --autosave-sec 15 > "$O/server.log" 2>&1 &
S=$!; for i in $(seq 1 120); do grep -q "Server listening" "$O/server.log" && break; sleep 1; done
timeout "${LIMIT:-240}" "$G" ${HEADLESS_PLAY:+--headless} --path "$R" --resolution 1280x720 -s tests/own_copy.gd -- --client --world galaxy --address 127.0.0.1 --port $1 --character alpha --dev-token dev-alpha --window-x 40 --window-y 40 > "$O/client.log" 2>&1
sleep 18; kill $S 2>/dev/null; wait $S 2>/dev/null
grep -E "^(PASS|FAIL|NOTE)|SCRIPT" "$O/client.log" | cut -c1-230
