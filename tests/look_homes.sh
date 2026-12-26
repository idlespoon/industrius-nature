#!/bin/bash
# Usage: tests/look.sh <window turn 1-4> <command...>. Takes a turn at having a game window, runs the command, gives the turn back.
P="/d/Program Files (x86)/Grok/Projects"; n=$1; shift; T="$P/IN_window_turn"; [ "$n" = 1 ] || T="${T}_$n"
for i in $(seq 170); do mkdir "$T" 2>/dev/null && break; [ $i = 170 ] && { echo "no turn: $(cat "$T"/*)"; exit 1; }; sleep 3; done
echo "class home worlds, $(date)" > "$T/who_homes.txt"; trap 'rm -f "$T/who_homes.txt"; rmdir "$T"' EXIT
n=$(powershell -NoProfile -Command "@(Get-CimInstance Win32_Process -Filter \"Name like 'Godot%'\" | ? { \$_.CommandLine -match 'Industrius_Nature_Play' -and \$_.CommandLine -match '--client' }).Count" | tr -d '\r')
[ "$n" = 0 ] || { echo "M is playing"; exit 1; }
"$@"
