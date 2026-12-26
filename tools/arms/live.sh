#!/bin/bash
# Real server plus windowed clients on the proving grounds. Usage: live.sh <job> [job ...]   One client per job.
cd "$(dirname "$0")/../.."; R="$LOCALAPPDATA/Godot/4.8"; P=${PORT:-28611}; W=${WORLD:-proving}
OUT="$(cygpath -m "$(pwd)")/tests/results/live"; mkdir -p "$OUT"; rm -rf "$OUT/save_$P"
rm -f "$OUT"/client_*.log
. tools/arms/turn.sh; TURN="${TURNS:-$PWD/..}/IN_window_turn_3"; [ -n "$HEADLESS_PLAY" ] || { take_turn || exit 1; trap end_turn EXIT; }
timeout ${T:-100} "$R/Godot_v4.8-stable_win64_console.exe" --headless --path . ${SERVER:+-s "$SERVER"} -- --server --world $W --port $P --persist-dir "$OUT/save_$P" --allow-dev-auth --dev-cheats --exit-when-empty > "$OUT/server.log" 2>&1 &
S=$!; sleep 7; N=0; PIDS=()
for J in "$@"; do
  rm -rf "$OUT/arms_$J"
  timeout ${T:-100} "$R/Godot_v4.8-stable_win64_console.exe" ${HEADLESS_PLAY:+--headless} --path . --position $((40 + N * 660)),60 -- --client --world $W --address 127.0.0.1 --port $P --character arms_$N --stay --ui-capture "$OUT/arms_$J" > "$OUT/client_$J.log" 2>&1 &
  PIDS+=($!); N=$((N + 1))
done
for X in "${PIDS[@]}"; do wait $X; done; kill $S 2>/dev/null
grep -hE "^(LIVE|CLICK|GROW|DUO)" "$OUT"/client_*.log "$OUT"/server.log; grep -hE "SCRIPT ERROR|ERROR|SHADER ERROR" -A2 "$OUT"/server.log "$OUT"/client_*.log | grep -v "^--" | sort | uniq -c | sort -rn | head -${N2:-24}; ls "$OUT"/arms_*/ | head -80
