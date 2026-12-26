#!/bin/bash
# Somebody goes far out on Saffra, leaves, comes back, and comes back once more after the server died without
# saving. Usage: tools/play_far.sh <udp port> <x,z>
cd "$(dirname "$0")/.." || exit 1
G="${GODOT:-$LOCALAPPDATA/Godot/4.8/Godot_v4.8-stable_win64_console.exe}"
R="$(pwd -W)/tests/results"
SAVE="$R/save_far_$$"
export FAR_AT="${2:-1500,-900}"
server() { FAR_CARRY=$1 timeout 150 "$G" --headless --path . -s res://tests/wide_server.gd -- --server --port "$PORT" --world galaxy --persist-dir "$SAVE" --autosave-sec 5 > "$R/far_server_$2.log" 2>&1 & }
client() { FAR_STAY=$1 timeout 110 "$G" --headless --path . -s res://tests/wide_client.gd -- --client --port "$PORT" --world galaxy --character "wanderer" --dev-token "dev-wanderer" --stay > "$R/far_client_$2.log" 2>&1; }
PORT=$1
server 1 a; sleep 25
client 22 a; sleep 4
client 40 b &
# The server kills itself while somebody is there, without saving. See FAR_CARRY in tests/wide_server.gd.
wait
server 0 b; sleep 25
client 6 c; sleep 3
wait
grep -h "^FAR\|Spawned\|sanitized\|SCRIPT" "$R/far_server_a.log" "$R/far_server_b.log" | uniq | tail -60; grep -h "^FAR\|SCRIPT" "$R/far_client_a.log" "$R/far_client_b.log" "$R/far_client_c.log"
rm -rf "$SAVE"
