#!/bin/bash
# Usage: tests/guarded.sh <command...>. Runs it only while nobody plays from M's folder. Looks every 10 s, and when a game or
# server from there starts it ends this run and everything the run started, and nothing else. Exit 99: stopped or not started.
plays() { powershell -NoProfile -Command "@(Get-CimInstance Win32_Process -Filter \"Name like 'Godot%'\" | ? { \$_.CommandLine -match '${MATCH:-Industrius_Nature_Play}' }).Count" | tr -d '\r'; }
[ "$(plays)" = 0 ] || { echo "M PLAYS, not started"; exit 99; }
"$@" & RUN=$!
while kill -0 $RUN 2>/dev/null; do
  for i in 1 2 3 4 5 6 7 8 9 10; do kill -0 $RUN 2>/dev/null || break; sleep 1; done
  if [ "$(plays)" != 0 ]; then
    # The whole tree below this run, read once from the list of processes.
    all=$(ps -ef | awk 'NR>1{print $2, $3}'); mine="$RUN"; more="$RUN"
    while [ -n "$more" ]; do next=""; for p in $more; do next="$next $(echo "$all" | awk -v p="$p" '$2==p{print $1}')"; done; more=$(echo $next); mine="$mine $more"; done
    for p in $mine; do w=$(cat /proc/$p/winpid 2>/dev/null); [ -n "$w" ] && taskkill //F //T //PID "$w" > /dev/null 2>&1; done
    echo "M PLAYS, stopped"; exit 99
  fi
done
wait $RUN
