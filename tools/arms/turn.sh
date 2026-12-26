# Only one game window at a time on this computer. Source this, then: take_turn; ...; end_turn
TURN="/d/Program Files (x86)/Grok/Projects/IN_window_turn"
windows_open() { powershell -NoProfile -Command "@(Get-CimInstance Win32_Process -Filter \"Name like 'Godot%'\" | Where-Object { \$_.CommandLine -notmatch '--headless' }).Count" | tr -d '\r'; }
owner_plays() { powershell -NoProfile -Command "@(Get-CimInstance Win32_Process | Where-Object { \$_.Name -notmatch 'powershell|bash|cmd' -and \$_.CommandLine -match 'Industrius_Nature_Play|Play_Galaxy' -and \$_.CommandLine -notmatch '--headless' }).Count" | tr -d '\r'; }
take_turn() {
  for i in $(seq 240); do
    if [ "$(date +%H)" = "23" ] && [ ! -f "$HOME/in_window_free" ]; then echo "NO TURN after 11 PM"; return 1; fi
    if [ "$(owner_plays)" = "0" ] && mkdir "$TURN" 2>/dev/null; then echo "Add weapons, classes and armor, $(date)" > "$TURN/weapons.txt"; return 0; fi
    # A turn that somebody forgot to end: old, and no window open.
    if [ -d "$TURN" ] && [ -n "$(find "$TURN" -maxdepth 0 -mmin +15)" ] && [ "$(windows_open)" = "0" ]; then rm -f "$TURN"/*.txt; rmdir "$TURN"; continue; fi
    sleep 10
  done; echo "NO TURN"; return 1
}
end_turn() { [ -f "$TURN/weapons.txt" ] && rm -f "$TURN/weapons.txt" && rmdir "$TURN"; }
