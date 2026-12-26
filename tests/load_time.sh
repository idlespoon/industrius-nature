#!/bin/bash
# Usage: tests/load_time.sh <save folder> [parts]. PLAY from the main menu with a copy of a save, and how long each step of building took.
cd "$(dirname "$0")/.."; . tests/turn.sh; TURN_WAIT=${TURN_WAIT:-500} take_turn || exit 1
O="$PWD/tests/results/load"; rm -rf "$O"; mkdir -p "$O/data"; cp -r "$1" "$O/data/persist_galaxy"; W="$(cygpath -m "$PWD")"
sed -e "s#^\$project = .*#\$project = '$W'#" -e "s#^\$data = .*#\$data = '$W/tests/results/load/data'#" -e 's#Start-Godot "--path `"$project`"#Start-Godot "--path `"$project`" --resolution 1280x720 -s tests/like_m.gd#' -e 's#Read-Host.*#Write-Host STOPPED#' Play_Galaxy.ps1 > "$O/run.ps1"
LOAD_TIMES=1 TRACE=1 ROLE=alpha PARTS=${2:-arrive} NEW_OUT="$W/tests/results/load" timeout 400 powershell -NoProfile -ExecutionPolicy Bypass -File "$(cygpath -w "$O/run.ps1")" | tail -1
grep -hE "^(PASS|FAIL|DONE|NOTE)|SCRIPT ERROR|at building" -A0 "$O/data/client_galaxy.log" | cut -c1-200
