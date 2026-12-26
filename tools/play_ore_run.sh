#!/bin/bash
# A real player on Saffra, without a window: calls the rover, drives to rich ground, scans and samples.
# Usage: tools/play_ore_run.sh <udp port>
cd "$(dirname "$0")/.." || exit 1
G="${GODOT:-$LOCALAPPDATA/Godot/4.8/Godot_v4.8-stable_win64_console.exe}"
R="${RESULTS:-$(cygpath -m "${TEMP:-/tmp}")/saffra_play}"
SAVE="$R/save_ore_$$"
mkdir -p "$SAVE"
timeout 480 "$G" --headless --path . -s res://tests/ore_run_server.gd -- --server --port "$1" --world galaxy --persist-dir "$SAVE" > "$R/ore_server.log" 2>&1 &
for _ in $(seq 90); do grep -q "listening\|Listening\|READY\|server up" "$R/ore_server.log" && break; sleep 1; done
timeout 400 "$G" --headless --path . -s res://tests/ore_run_client.gd -- --client --port "$1" --world galaxy --character wanderer --dev-token dev-wanderer --stay > "$R/ore_client.log" 2>&1
wait
grep -h "^PASS\|^FAIL\|^OK\|^     \|SCRIPT\|Parse" -A1 "$R/ore_client.log" | grep -v "^--"
grep -h "^PLAY\|SCRIPT\|Parse" -A1 "$R/ore_server.log" | grep -v "^--" | tail -25
rm -rf "$SAVE"
