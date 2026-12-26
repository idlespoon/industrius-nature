#!/bin/bash
# Usage: tools/world/shots.sh <site> <out folder> "<views>" [columns]. See place_shots.gd. Ends with one sheet of all views.
cd "$(dirname "$0")/../.." || exit 1
G="${GODOT:-$LOCALAPPDATA/Godot/4.8/Godot_v4.8-stable_win64_console.exe}"
timeout 100 "$G" --path . --resolution ${RES:-1280x720} -s tools/world/place_shots.gd -- "$1" "$2" "$3" 2>&1 | grep -E "ERROR|draws|ms |at: .*res:" | grep -v "String\|string_name\|clear (core\|PagedAlloc\|resources still\|~Dep" | head -40
list=(); for v in $(echo "$3" | tr ';' '\n' | cut -d: -f1); do list+=("$2/$1_$v.jpg"); done
timeout 40 "$G" --headless --path . -s tools/scifi/montage.gd -- "$2/$1_sheet.jpg" "${4:-2}" "${list[@]}" 2>&1 | grep "SCRIPT ERROR"
