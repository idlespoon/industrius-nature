#!/bin/bash
# A real player salvages a crash site. Usage: tools/play_salvage.sh <udp port> <vehicle> [terminal key] [satellite|pod|meteor]
# HEADLESS_PLAY=1 plays without a window, and without pictures.
cd "$(dirname "$0")/.." || exit 1
G="${GODOT:-$LOCALAPPDATA/Godot/4.8/Godot_v4.8-stable_win64_console.exe}"
R="$(pwd -W)/tests/results"
mkdir -p "$R/salvage"
rm -f "$R/salvage/salvage_$2_"*.png
export SALVAGE_KIND="$2" SALVAGE_WORLD="${3:-cinder}" SALVAGE_FALL="${4:-pod}" SALVAGE_SHOTS="$R/salvage"
timeout 170 "$G" --headless --path . -s res://tests/salvage_server.gd -- --server --port "$1" --world galaxy --persist-dir "$R/save_salvage_$$" > "$R/salvage_server.log" 2>&1 &
sleep 9
timeout 160 "$G" ${HEADLESS_PLAY:+--headless} --path . --resolution 1280x720 -s res://tests/salvage_client.gd -- --client --port "$1" --world galaxy --character "scrapper" --dev-token "dev-scrapper" --stay > "$R/salvage_client.log" 2>&1
kill %1 2>/dev/null
wait
grep -h "^SALVAGE\|^SEES\|^RIDING\|^LEFT\|^HULL\|^PAID\|SCRIPT ERROR" -A1 "$R/salvage_client.log" "$R/salvage_server.log" | grep "^SALVAGE\|^SEES\|^RIDING\|^LEFT\|^HULL\|^PAID\|SCRIPT\|at:"
