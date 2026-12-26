#!/bin/bash
# Pictures of Saffra in tests/results/saffra. Usage: tools/window_turn.sh 3 bash tools/film_saffra.sh views drive_scout_rover
cd "$(dirname "$0")/.." || exit 1
G="${GODOT:-$LOCALAPPDATA/Godot/4.8/Godot_v4.8-stable_win64_console.exe}"
timeout "${FILM_TIME:-300}" "$G" --path . --fixed-fps 30 --resolution 1600x900 -s res://tests/saffra_film.gd -- "$(pwd -W)/tests/results/saffra" "$@" > tests/results/saffra.log 2>&1
grep "draws\|late\|SCRIPT\|wheel" -A1 tests/results/saffra.log | grep -v "^--" | head -40
