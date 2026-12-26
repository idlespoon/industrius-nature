#!/bin/bash
# Usage: tests/headless.sh <port> <server script>. Runs a check on a real server with one real client, no window.
# SAVE=<folder> starts from a copy of that save. The script prints PASS and FAIL lines and ends with "TEST DONE".
cd "$(dirname "$0")/.."; O=tests/results/$(basename "$2" .gd); rm -rf $O; mkdir -p $O; R="$(cygpath -m "$PWD")"; [ -n "$SAVE" ] && cp -r "$SAVE" "$O/save"
G="${GODOT:-$LOCALAPPDATA/Godot/4.8/Godot_v4.8-stable_win64_console.exe}"
timeout "${LIMIT:-170}" "$G" --headless --path . -s "$2" -- --server --port "$1" --world galaxy --allow-dev-auth --persist-dir "$R/$O/save" --result "$R/$O/server.txt" > $O/server.log 2>&1 & S=$!
# A client gives up after ten seconds, and a server that still builds its world does not answer.
for i in $(seq 120); do grep -q "^LISTENING" $O/server.log && break; sleep 1; done; sleep 15; timeout $((${LIMIT:-170} - 25)) "$G" --headless --path . -- --client --world galaxy --address 127.0.0.1 --port "$1" --character alpha --dev-token dev-alpha --stay > $O/client.log 2>&1 & C=$!; A=
# With COMES_BACK=<times> the script asks for a new client with a line "CLIENT AGAIN" each time it has sent the last one away.
[ -n "$COMES_BACK" ] && { for t in $(seq $COMES_BACK); do for i in $(seq ${LIMIT:-170}); do [ "$(grep -c "^CLIENT AGAIN" $O/server.log)" -ge $t ] && break; sleep 1; done; "$G" --headless --path . -- --client --world galaxy --address 127.0.0.1 --port "$1" --character alpha --dev-token dev-alpha --stay > $O/client_$t.log 2>&1 & echo $! >> $O/pids; done; } & A=$!
for i in $(seq $((${LIMIT:-170} * 41 / 100))); do grep -qE "TEST DONE|SCRIPT ERROR|Parse Error" $O/server.log && break; sleep 2; done
kill $S $C $A $(cat $O/pids 2>/dev/null) 2>/dev/null; wait 2>/dev/null; grep -hE "^(PASS|FAIL)|SCRIPT ERROR|DONE" -A1 $O/server.log $O/client.log | grep -v "^--\|brought back" | cut -c1-220
