#!/bin/bash
# Films Saffra, then plays it over a real connection far from the pads. Pictures in tests/results/saffra, words on the
# screen. Usage: tools/window_turn.sh 3 bash tools/play_saffra.sh <udp port> [film parts]
cd "$(dirname "$0")/.." || exit 1
G="${GODOT:-$LOCALAPPDATA/Godot/4.8/Godot_v4.8-stable_win64_console.exe}"
R="${RESULTS:-$(cygpath -m "${TEMP:-/tmp}")/saffra_play}"
export RESULTS="$R"
SAVE="$R/save_play_$$"
PORT=$1; shift
export PLAY_GUN="${PLAY_GUN:-pulse_rifle}"
[ $# -gt 0 ] && FILM_TIME="${FILM_TIME:-280}" bash tools/film_saffra.sh "$@"
mkdir -p "$SAVE" "$R/saffra"
timeout 580 "$G" --headless --path . -s res://tests/far_play_server.gd -- --server --port "$PORT" --world galaxy --persist-dir "$SAVE" > "$R/saffra_server.log" 2>&1 &
# A busy PC takes minutes to load.
for _ in $(seq 60); do grep -q "listening\|Listening\|READY\|server up" "$R/saffra_server.log" && break; sleep 1; done
FAR_SHOTS="$R/saffra" timeout "${PLAY_TIME:-520}" "$G" --path . --resolution 1600x900 -s res://tests/far_play_client.gd -- --client --port "$PORT" --world galaxy --character wanderer --dev-token dev-wanderer --stay > "$R/saffra_client.log" 2>&1
wait
grep -h "^PLAY\|SCRIPT\|Parse" -A1 "$R/saffra_server.log" | grep -v "^--" | head -60
grep -h "^FAR\|SCRIPT\|Parse" -A1 "$R/saffra_client.log" | grep -v "^--" | head -40
rm -rf "$SAVE"
