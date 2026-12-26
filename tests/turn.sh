# Source this before opening a game window. Only one thread on this PC may have a window at a time.
TURN="/d/Program Files (x86)/Grok/Projects/IN_window_turn"; TURN_NAME="ships-$$"
playing() { powershell -NoProfile -Command "@(Get-CimInstance Win32_Process -Filter \"Name like 'Godot%'\" | ? { \$_.CommandLine -match 'Industrius_Nature_Play' -and \$_.CommandLine -match '--client' }).Count" | tr -d '\r'; }
take_turn() { # waits up to TURN_WAIT seconds
  local ends=$((SECONDS + ${TURN_WAIT:-900}))
  while [ $SECONDS -lt $ends ]; do
    if [ "$(playing)" = 0 ] && mkdir "$TURN" 2>/dev/null; then
      echo "ships thread, $(date '+%F %T')" > "$TURN/$TURN_NAME.txt"; echo "turn taken $(date +%T)"; return 0
    fi
    sleep 5
  done
  echo "FAIL no turn: $(cat "$TURN"/* 2>/dev/null)"; return 1
}
give_turn() { [ -f "$TURN/$TURN_NAME.txt" ] && rm "$TURN/$TURN_NAME.txt" && rmdir "$TURN" && echo "turn given back $(date +%T)"; }
trap give_turn EXIT
