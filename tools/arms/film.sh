#!/bin/bash
# Films close combat and lays the pictures out in sheets. SHOTS=arc_blade_azure,guard,enemies tools/arms/film.sh
cd "$(dirname "$0")/../.."; R="$(cygpath -m "$PWD")"; export FILM_OUT="$R/tests/results/film"; mkdir -p "$FILM_OUT"; rm -f "$FILM_OUT"/*.jpg
. tools/arms/turn.sh; TURN="${TURNS:-$PWD/..}/IN_window_turn_3" # shared with the movement work
for i in $(seq 40); do [ "$(owner_plays)" = 0 ] && mkdir "$TURN" 2>/dev/null && GOT=1 && break; sleep 5; done; [ -n "$GOT" ] || { echo "NO TURN"; ls "$TURN"; exit 1; }
echo "Add weapons, classes and armor, $(date)" > "$TURN/weapons.txt"
G="${GODOT:-$LOCALAPPDATA/Godot/4.8/Godot_v4.8-stable_win64_console.exe}"
timeout "${LIMIT:-240}" "$G" --path . --resolution 640x360 --windowed --position 20,20 --fixed-fps 60 --max-fps 30 -s tests/fight_film.gd > "$FILM_OUT/log.txt" 2>&1
rm -f "$TURN/weapons.txt"; rmdir "$TURN"
grep "SCRIPT ERROR\|Parse Error" -A2 "$FILM_OUT/log.txt" | sort | uniq -c | sort -rn | head -6
cd "$FILM_OUT"; for s in $(ls *.jpg 2>/dev/null | sed 's/_[0-9]*\.jpg$//' | sort -u); do ffmpeg -v error -y -start_number 0 -i "${s}_%03d.jpg" -vf "scale=480:-1,tile=4x${ROWS:-5}" -frames:v ${SHEETS:-1} "sheet_$s.jpg"; done; ls sheet_* 2>/dev/null
