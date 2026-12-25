#!/bin/bash
# Films a real player driving, as pictures in tests/results/shots. Usage: tools/capture_ride.sh <kind> <udp port>
cd "$(dirname "$0")/.." || exit 1
G="${GODOT:-$LOCALAPPDATA/Godot/4.8/Godot_v4.8-stable_win64_console.exe}"
R="$(pwd -W)/tests/results"
W="${VEHICLE_WORLD:-res://scenes/world/tidewater/tidewater.tscn}"
mkdir -p "$R/shots"
rm -f "$R/ride_$1$VEHICLE_TAG.json"
export VEHICLE_KIND="$1" VEHICLE_ROLE=drive VEHICLE_REPORT="$R/ride_$1$VEHICLE_TAG.json"
timeout 190 "$G" --headless --path . -s res://tests/vehicle_server.gd -- --server --port "$2" --world "$W" --persist-dir "$R/save_ride_$1${VEHICLE_TAG}_$$" > "$R/ride_$1${VEHICLE_TAG}_server.log" 2>&1 &
sleep 7
VEHICLE_SHOTS="$R/shots" timeout 175 "$G" --path . --resolution 1280x720 -s res://tests/vehicle_client.gd -- --client --port "$2" --world "$W" --character "cam_$1" --dev-token "dev-$1" --stay > "$R/ride_$1${VEHICLE_TAG}_client.log" 2>&1
kill %1 2>/dev/null
wait
