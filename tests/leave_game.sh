#!/usr/bin/env bash
# Opens a game like M's start file: a server of its own, then a client as alpha. Leaves, waits, presses PLAY again.
#   tests/leave_game.sh <port> [seconds to stay away, with commas] [menu]     no window
cd "$(dirname "$0")/.."
GODOT="${GODOT:-$LOCALAPPDATA/Godot/4.8/Godot_v4.8-stable_win64_console.exe}"
port="$1"; out="tests/results/leave_$port"; rm -rf "$out"; mkdir -p "$out"
full="$(cygpath -w "$PWD/$out")"
export APPDATA="$full" MENU_WITHOUT_WINDOW=1 STAYS="${2:-5}"
"$GODOT" --headless --path . --log-file "$full\\server.log" -- --server --world galaxy --dev-cheats --port "$port" --persist-dir "$full\\saves" --autosave-sec 600 > "$out/server.txt" 2>&1 &
server=$!
for _ in $(seq 120); do grep -q "Server listening" "$out/server.txt" && break; sleep 1; done
first=--client; [ "$3" = menu ] && { first=--menu; export OPENS_MENU=1; }
timeout "${LIMIT:-400}" "$GODOT" --headless --path . --log-file "$full\\client.log" -s tests/leave_game.gd -- $first --world galaxy --address 127.0.0.1 --port "$port" --character alpha --dev-token dev-alpha > "$out/client.txt" 2>&1
kill $server 2>/dev/null
grep -E "^(PASS|FAIL|DONE)|SCRIPT ERROR" "$out/client.txt"
echo "server:"; grep -E "Removed peer|saved|SCRIPT ERROR" "$out/server.txt" | head
