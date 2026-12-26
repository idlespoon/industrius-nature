#!/bin/bash
# tests/film.gd in a small window. Threads take turns with the folder IN_window_turn_3. Arguments: folder, shots.
cd "$(dirname "$0")/../.."; T=../IN_window_turn_3
mkdir "$T" 2>/dev/null || { echo "somebody else has the window"; exit 1; }
trap 'rmdir "$T"' EXIT
timeout ${LIMIT:-100} "${GODOT:-$LOCALAPPDATA/Godot/4.8/Godot_v4.8-stable_win64_console.exe}" --path . --resolution 640x640 --fixed-fps 60 --audio-driver Dummy -s tests/film.gd -- "$@" 2>&1 | grep -E "filmed|  act|  trace|ERROR|at:" | head -${LINES_MAX:-20}
