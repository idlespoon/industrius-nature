#!/bin/bash
# tests/look_at.gd in a small window. Threads take turns with the folder IN_window_turn_3. Arguments: folder, boots, body or hair, people.
cd "$(dirname "$0")/../.."; T=../IN_window_turn_3
mkdir "$T" 2>/dev/null || { echo "somebody else has the window"; exit 1; }
trap 'rmdir "$T"' EXIT
timeout ${LIMIT:-100} "${GODOT:-$LOCALAPPDATA/Godot/4.8/Godot_v4.8-stable_win64_console.exe}" --path . --resolution 720x720 --fixed-fps 60 --audio-driver Dummy -s tests/look_at.gd -- "$@" 2>&1 | grep -E "filmed|ERROR|at:" | head -20
