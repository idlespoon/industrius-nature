#!/bin/bash
# Usage: tests/empty_wait.sh <port>. A hosted game waits for a player who comes back soon, and ends by itself when nobody does.
cd "$(dirname "$0")/.."; O=tests/results/empty_wait; rm -rf $O; mkdir -p $O; R="$(cygpath -m "$PWD")"
G="${GODOT:-$LOCALAPPDATA/Godot/4.8/Godot_v4.8-stable_win64_console.exe}"
timeout 400 "$G" --headless --path . -- --server --port "$1" --world galaxy --allow-dev-auth --exit-when-empty --persist-dir "$R/$O/save" --result "$R/$O/server.txt" > $O/server.log 2>&1 & S=$!
for i in $(seq 90); do grep -q "Server listening" $O/server.log && break; sleep 0.5; done
come() { timeout 100 "$G" --headless --path . -- --client --world galaxy --address 127.0.0.1 --port "$P" --character alpha --dev-token dev-alpha --stay > $O/client$1.log 2>&1 & C=$!
	for i in $(seq 90); do [ "$(grep -c 'Spawned peer' $O/server.log)" -ge "$1" ] && break; sleep 1; done
	[ "$(grep -c 'Spawned peer' $O/server.log)" -ge "$1" ] && echo "PASS came in, time $1" || echo "FAIL did not come in, time $1"
	sleep 5; powershell -NoProfile -Command "Get-CimInstance Win32_Process -Filter \"Name like 'Godot%'\" | ? { \$_.CommandLine -match '--client' -and \$_.CommandLine -match '--port $P ' } | % { Stop-Process -Id \$_.ProcessId -Force }"; wait $C 2>/dev/null; }
P=$1; come 1; sleep 25; kill -0 $S 2>/dev/null && echo "PASS the server still waits after 25 s" || echo "FAIL the server left too early"
come 2; B=$SECONDS; for i in $(seq 140); do kill -0 $S 2>/dev/null || break; sleep 1; done
kill -0 $S 2>/dev/null && echo "FAIL the server never ended" || echo "PASS the server ended by itself after $((SECONDS - B)) s"
