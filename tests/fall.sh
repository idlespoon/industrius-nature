#!/bin/bash
# Usage: tests/fall.sh <port>. Drops a player out of the world in several places. No window needed.
cd "$(dirname "$0")/.."; O=tests/results/fall; rm -rf $O; mkdir -p $O; R="$(cygpath -m "$PWD")"
G="${GODOT:-$LOCALAPPDATA/Godot/4.8/Godot_v4.8-stable_win64_console.exe}"
timeout 170 "$G" --headless --path . -s tests/fall_server.gd -- --server --port "$1" --world galaxy --allow-dev-auth --persist-dir "$R/$O/save" --result "$R/$O/server.txt" > $O/server.log 2>&1 & S=$!
sleep 22; timeout 145 "$G" --headless --path . -- --client --world galaxy --address 127.0.0.1 --port "$1" --character alpha --dev-token dev-alpha --stay > $O/client.log 2>&1 & C=$!
for i in $(seq 70); do grep -q "FALL TEST DONE" $O/server.log && break; sleep 2; done
kill $S $C 2>/dev/null; wait 2>/dev/null; grep -hE "^(PASS|FAIL)|SCRIPT ERROR|DONE" -A1 $O/server.log $O/client.log | grep -v "^--\|brought back" | cut -c1-200
