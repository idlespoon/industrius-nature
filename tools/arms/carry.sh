#!/bin/bash
# Films weapons in the hand while the player moves. WEAPONS=a,b SHOTS="walk sprint" BODY=regular_female GEAR=... tools/arms/carry.sh
cd "$(dirname "$0")/../.."; R="$(cygpath -m "$PWD")"; O="$R/tests/results/carry"; mkdir -p "$O"
. tools/arms/turn.sh; TURN="${TURNS:-$PWD/..}/IN_window_turn_3"
for i in $(seq 100); do [ "$(owner_plays)" = 0 ] && mkdir "$TURN" 2>/dev/null && GOT=1 && break; sleep 5; done; [ -n "$GOT" ] || { echo "NO TURN"; exit 1; }
trap 'rmdir "$TURN"' EXIT
for w in ${WEAPONS//,/ }; do HELD=$w timeout "${LIMIT:-100}" "$LOCALAPPDATA/Godot/4.8/Godot_v4.8-stable_win64_console.exe" --path . --resolution 640x640 --windowed --position 20,20 --fixed-fps 60 --max-fps 60 --audio-driver Dummy -s tests/film.gd -- "$O" ${SHOTS:-jog sprint} > "$O/log.txt" 2>&1; grep "filmed" "$O/log.txt"; grep "SCRIPT ERROR\|Parse" -A2 "$O/log.txt" | head -5; done
