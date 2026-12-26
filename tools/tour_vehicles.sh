#!/bin/bash
# A real player drives every vehicle on every world. Usage: tools/tour_vehicles.sh <udp port> [terminal key part] [kinds, comma separated]
cd "$(dirname "$0")/.." || exit 1
G="${GODOT:-$LOCALAPPDATA/Godot/4.8/Godot_v4.8-stable_win64_console.exe}"
R="$(pwd -W)/tests/results"
mkdir -p "$R/tour"
rm -f "$R"/tour/tour_*.png
export TOUR="$2" TOUR_KINDS="$3" TOUR_SHOTS="$R/tour"
timeout ${TOUR_TIME:-560} "$G" --headless --path . -s res://tests/tour_server.gd -- --server --port "$1" --world galaxy --persist-dir "$R/save_tour_$$" > "$R/tour_server.log" 2>&1 &
sleep 9
timeout ${TOUR_TIME:-560} "$G" ${HEADLESS_PLAY:+--headless} --path . --resolution 1280x720 -s res://tests/tour_client.gd -- --client --port "$1" --world galaxy --character "tourist" --dev-token "dev-tourist" --stay > "$R/tour_client.log" 2>&1
kill %1 2>/dev/null
wait
grep -h "^RIDE\|^TOUR no\|SCRIPT ERROR" -A1 "$R/tour_client.log" "$R/tour_server.log" | grep "^RIDE\|^TOUR\|SCRIPT\|at:"
