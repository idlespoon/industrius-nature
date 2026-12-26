#!/bin/bash
# Usage: tests/newcomer.sh <port> <name> <host parts> [guest parts]. New players in an empty user folder.
cd "$(dirname "$0")/.."; R="$(cygpath -m "$PWD")"; O="${RESULTS:-$R/tests/results}/new_$2"; mkdir -p "$O"
[ -n "$HEADLESS_PLAY" ] && export MENU_WITHOUT_WINDOW=1 PLAY_WITHOUT_WINDOW=1
G="${GODOT:-$LOCALAPPDATA/Godot/4.8/Godot_v4.8-stable_win64_console.exe}"
run() { # role, parts, window x
  D="$R/$O/user_$1"; [ -n "$KEEP" ] || rm -rf "$O/user_$1"; mkdir -p "$D"
  APPDATA="$(cygpath -w "$D")" ROLE=$1 PARTS=$2 NEW_PORT=$PORT NEW_OUT="$R/$O" timeout "${LIMIT:-110}" "$G" ${HEADLESS_PLAY:+--headless} --path . --resolution ${RES:-1280x720} -s tests/${SCRIPT:-newcomer}.gd -- --window-x "$3" --window-y 40 > "$O/$1.log" 2>&1
}
PORT=$1
run host "$3" 40 &
if [ -n "$4" ]; then sleep "${GUEST_AFTER:-20}"; run guest "$4" 700 & fi
wait
grep -hE "^(PASS|FAIL|NOTE|DONE)" "$O"/host.log; [ -n "$4" ] && grep -hE "^(PASS|FAIL|NOTE|DONE)" "$O"/guest.log
for who in host guest; do [ -f "$O/$who.log" ] && { echo "-- $who problems"; grep -E "ERROR|WARN" -A1 "$O/$who.log" | sort | uniq -c | sort -rn | head -12; }; done
