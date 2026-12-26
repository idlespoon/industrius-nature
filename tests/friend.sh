#!/bin/bash
# Usage: tests/friend.sh <port>. The owner's world as Play_Galaxy starts it, the owner as alpha, and a friend who joins
# from the menu with a character of their own. A second alpha from this PC's network address must be refused.
cd "$(dirname "$0")/.."; R="$(cygpath -m "$PWD")"; O="tests/results/friend$1"; rm -rf "$O"; mkdir -p "$O/user_guest"
G="${GODOT:-$LOCALAPPDATA/Godot/4.8/Godot_v4.8-stable_win64_console.exe}"
timeout 230 "$G" --headless --path . -- --server --world galaxy --dev-cheats --cheats-here-only --port "$1" --persist-dir "$R/$O/save" --result "$R/$O/server.txt" > "$O/server.log" 2>&1 & S=$!
for i in $(seq 160); do grep -q LISTENING "$O/server.txt" 2>/dev/null && break; sleep 0.5; done
LAN=$(ipconfig | grep IPv4 | head -1 | sed 's/.*: //; s/\r//')
timeout 45 "$G" --headless --path . -- --client --world galaxy --address "$LAN" --port "$1" --character alpha --dev-token dev-alpha > "$O/stranger.log" 2>&1
timeout 200 "$G" --headless --path . -- --client --world galaxy --address 127.0.0.1 --port "$1" --character alpha --dev-token dev-alpha > "$O/owner.log" 2>&1 & A=$!
sleep 15
# The friend comes in through the network address, then once more from this computer, where free building is allowed.
for way in "$LAN no" "127.0.0.1 yes"; do set -- "$1" $way # each address gives the friend a separate identity, so also a separate name
MENU_WITHOUT_WINDOW=1 APPDATA="$(cygpath -w "$R/$O/user_guest")" GUEST_NAME="Rook$3" ROLE=guest PARTS="${PARTS:-cheat}" JOIN_ADDRESS=$2 CHEATS=$3 NEW_PORT=$1 NEW_OUT="$R/$O" timeout 80 "$G" ${VERB:-} --path . --resolution 960x540 -s tests/newcomer.gd -- --window-x 40 --window-y 40 >> "$O/guest.log" 2>&1
done
kill $A $S 2>/dev/null; wait 2>/dev/null
grep -E "^(PASS|FAIL|NOTE|DONE)" "$O/guest.log"
check() { grep -q "$2" "$O/server.log" && echo "PASS $1" || echo "FAIL $1"; }
check "alpha from another address is refused" "development identity from another computer"
check "the owner is in" "as character alpha"
grep -E "Spawned|refused|SCRIPT ERROR" "$O/server.log"
