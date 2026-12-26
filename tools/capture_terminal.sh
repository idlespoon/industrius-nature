#!/bin/bash
# Films a player using a vehicle terminal. Usage: tools/capture_terminal.sh <terminal key> <udp port> [world]
cd "$(dirname "$0")/.." || exit 1
G="${GODOT:-$LOCALAPPDATA/Godot/4.8/Godot_v4.8-stable_win64_console.exe}"
R="$(pwd -W)/tests/results"
W="${3:-galaxy}"
mkdir -p "$R/shots"
export TERMINAL="$1" VEHICLE_SHOTS="$R/shots"
timeout 230 "$G" --headless --path . -s res://tests/terminal_server.gd -- --server --port "$2" --world "$W" --persist-dir "$R/save_terminal_$1_$$" > "$R/terminal_$1_server.log" 2>&1 &
sleep 7
timeout 215 "$G" --path . --resolution 1280x720 -s res://tests/terminal_client.gd -- --client --port "$2" --world "$W" --character "buyer" --dev-token "dev-buyer" --stay > "$R/terminal_$1_client.log" 2>&1
kill %1 2>/dev/null
wait
grep -h "^TERMINAL\|SCRIPT ERROR" -A1 "$R/terminal_$1_client.log" "$R/terminal_$1_server.log"
