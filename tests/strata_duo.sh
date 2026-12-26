#!/bin/bash
# Usage: tests/strata_duo.sh <port> [window]. Scan, sample, pump, refine and take with two players, then the server restarts on the same save.
# Without "window" both clients run headless and take no pictures. Everything it writes stays in tests/results/strata_<port>.
cd "$(dirname "$0")/.."; R="$(cygpath -m "$PWD")"; O="tests/results/strata_$1"; rm -rf "$O"; mkdir -p "$O"
G="${GODOT:-$LOCALAPPDATA/Godot/4.8/Godot_v4.8-stable_win64_console.exe}"; P="$R/$O/save"; PORT=$1
[ "$2" = window ] && LOOK="--audio-driver Dummy --resolution 1280x720" || LOOK="--headless"
server() { # A new APPDATA each time, so that the test can become admin
	mkdir -p "$O/user$1"
	APPDATA="$(cygpath -w "$R/$O/user$1")" timeout 420 "$G" --headless --path . -- --server --port "$PORT" --world galaxy --allow-dev-auth --dev-cheats --persist-dir "$P" --result "$R/$O/server.txt" > "$O/server$1.log" 2>&1 & S=$!
	for i in $(seq 240); do grep -q "Server listening" "$O/server$1.log" && break; sleep 0.5; done
}
client() { # name parts tag
	mkdir -p "$O/$3" "$O/user_$1"
	APPDATA="$(cygpath -w "$R/$O/user_$1")" TOUR_OUT="$R/$O/$3" TOUR="$2" timeout 330 "$G" --path . $LOOK -s tests/strata_tour.gd -- --client --world galaxy --address 127.0.0.1 --port "$PORT" --character "$1" --dev-token "dev-$1" --window-x 40 --window-y 40 --result "$R/$O/$3.txt" > "$O/$3.log" 2>&1
}
# Killing the console program leaves the game behind it running, so stop the server by its port.
stop() { powershell -NoProfile -Command "Get-CimInstance Win32_Process -Filter \"Name like 'Godot%'\" | Where-Object { \$_.CommandLine -match '--port $PORT ' } | ForEach-Object { Stop-Process -Id \$_.ProcessId -Force -ErrorAction SilentlyContinue }"; wait $S 2>/dev/null; }
if [ -n "$PARTS" ]; then # some parts with one player, such as PARTS=show for pictures
	server 1; client alpha "$PARTS" solo; stop
	grep -E "^(PASS|FAIL|at )|SCRIPT ERROR|Parse Error" -A1 "$O/solo.log" | grep -v "^--" | awk '!s[$0]++' | cut -c1-420; exit
fi
if [ -n "$PAIR" ]; then # alpha scans and drills without a window, bravo looks on, for pictures
	server 1; L="$LOOK"; LOOK="--headless"; client alpha model a1 & A=$!; LOOK="$L"; client bravo look b1 & B=$!; wait $A $B; stop
	for f in a1 b1; do echo "== $f"; grep -E "^(PASS|FAIL|at )|SCRIPT ERROR|Parse Error" -A1 "$O/$f.log" | grep -v "^--" | awk '!s[$0]++' | cut -c1-300; done; exit
fi
if [ -n "$SHARE" ]; then # a machine shared through a company, with two real players
	server 1; client alpha lend a1 & A=$!; client bravo borrow b1 & B=$!; wait $A $B; stop
	for f in a1 b1; do echo "== $f"; grep -E "^(PASS|FAIL|at )|SCRIPT ERROR|Parse Error" -A1 "$O/$f.log" | grep -v "^--" | awk '!s[$0]++' | cut -c1-420; done
	grep -hE "SCRIPT ERROR|Parse Error" -A3 "$O"/server?.log | sort | uniq -c | head; exit
fi
server 1; client alpha dig a1 & A=$!; client bravo watch b1 & B=$!; wait $A $B; stop
server 2; client alpha after a2; stop
for f in a1 b1 a2; do echo "== $f"; grep -E "^(PASS|FAIL|at )|SCRIPT ERROR|Parse Error" -A1 "$O/$f.log" | grep -v "^--" | awk '!s[$0]++' | cut -c1-420; done
grep -hE "SCRIPT ERROR|Parse Error" -A3 "$O"/server?.log | sort | uniq -c | head -20
