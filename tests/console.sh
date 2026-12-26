#!/bin/bash
# Usage: tests/console.sh <port> [first|again|far|places|wedge|worlds|new|home|tour|sky|look] [address]. The admin console on a real server with one client, no window.
# Parts run after each other and share a save: "first" chooses the password that the others need.
# For "far", give this computer's own network address, so that the server does not see a local player.
cd "$(dirname "$0")/.."; P=${2:-first}; O=tests/results/console; [ "$P" = look ] && O=tests/results/console_look; R="$(cygpath -m "$PWD")"
[ "$P" = first ] || [ "$P" = look ] && rm -rf "$O"; mkdir -p "$O/user"; rm -f "$O/server.txt"
G="${GODOT:-$LOCALAPPDATA/Godot/4.8/Godot_v4.8-stable_win64_console.exe}"
WHO=(--character alpha --dev-token dev-alpha); [ "$P" = far ] && WHO=(--name Guest --tag 4821)
export APPDATA="$(cygpath -w "$R/$O/user")" PART=$P HEADLESS_PLAY=1
SHOW=(--headless); [ "$P" = look ] && unset HEADLESS_PLAY && SHOW=(--audio-driver Dummy --resolution 1280x720) # "look" opens a window and takes pictures
timeout $((${LIMIT:-230} + 400)) "$G" --headless --path . -- --server --world galaxy --dev-cheats --allow-dev-auth --port "$1" --persist-dir "$R/$O/save" --result "$R/$O/server.txt" > "$O/server_$P.log" 2>&1 & S=$!
for i in $(seq 500); do grep -q LISTENING "$O/server.txt" 2>/dev/null && break; sleep 0.5; done
timeout "${LIMIT:-230}" "$G" "${SHOW[@]}" --path . -s tests/console_client.gd -- --client --stay --world galaxy --address "${3:-127.0.0.1}" --port "$1" "${WHO[@]}" > "$O/client_$P.log" 2>&1 & C=$!
while kill -0 $C 2>/dev/null; do grep -qE "TEST DONE|FAIL spawn" "$O/client_$P.log" && break; grep -A3 "SCRIPT ERROR" "$O/client_$P.log" | grep -q "console_client.gd\|Parse" && sleep 2 && break; sleep 0.5; done; sleep 1
# Killing the console program leaves the game behind it running, so stop both by their port.
powershell -NoProfile -Command "Get-CimInstance Win32_Process -Filter \"Name like 'Godot%'\" | Where-Object { \$_.CommandLine -match '--port $1 ' } | ForEach-Object { Stop-Process -Id \$_.ProcessId -Force -ErrorAction SilentlyContinue }"
wait 2>/dev/null
grep -E "^FAIL|TEST DONE" "$O/client_$P.log"; echo "passed: $(grep -c ^PASS "$O/client_$P.log")"
for side in client server; do echo "-- $side problems"; grep -E "ERROR|Parse" -A2 "$O/${side}_$P.log" | grep -v "^--" | sort | uniq -c | sort -rn | head -12; done
