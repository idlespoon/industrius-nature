# Presses PLAY from M's folder with a copied save, through both start files, then hosts a new Vanguard.
cd "/d/Program Files (x86)/Grok/Projects/IN_SciFi"; . tests/turn.sh; TURN_WAIT=300 take_turn || { echo "NO TURN"; exit 1; }
W="/d/Program Files (x86)/Grok/Projects"; PL="$W/Industrius_Nature_Play"; B=$(ls -d "$W"/Industrius_Nature_Saves/* | tail -1); D="$PL/play_data/press_check"
export OUT0="$PWD/tests/results/press"; rm -rf "$OUT0"; mkdir -p "$OUT0" "$D" "$PL/tests"
cp tests/newcomer.gd tests/like_m.gd tests/first_hour.gd tests/home_play.gd "$PL/tests/"
for l in Play_Galaxy Play_Voidstead; do
  rm -rf "$D"; mkdir -p "$D"; cp -rp "$B/persist_galaxy" "$B/appdata" "$D/"
  sed -e "s#^\$project = .*#\$project = '$(cygpath -m "$PL")'#" -e "s#^\$data = .*#\$data = Join-Path \$project 'play_data/press_check'#" -e 's#Start-Godot "--path `"$project`"#Start-Godot "--path `"$project`" --resolution 1280x720 -s tests/like_m.gd#' -e 's#Read-Host.*#Write-Host STOPPED#' "$PL/$l.ps1" > "$TEMP/press_$l.ps1"
  grep -c "like_m" "$TEMP/press_$l.ps1"
  P1=${PARTS:-arrive,hold,pod,trade}; [ $l = Play_Voidstead ] && P1=${PARTS:-arrive,hold,pod}
  mkdir -p "$OUT0/$l"
  ROLE=alpha PARTS=$P1 NEW_OUT="$(cygpath -m "$OUT0/$l")" timeout 420 powershell -NoProfile -ExecutionPolicy Bypass -File "$(cygpath -w "$TEMP/press_$l.ps1")" | tail -2
  cp "$D"/*.log "$OUT0/$l/"; echo "== $l"; grep -hE "^(PASS|FAIL|DONE)|SCRIPT ERROR" "$OUT0/$l/client_galaxy.log" | cut -c1-230; grep -c "SCRIPT ERROR" "$OUT0/$l/server_galaxy.log"
done
rm -rf "$D"; mkdir -p "$OUT0/new/user"
[ -n "$NO_HOST" ] || ( cd "$PL"; APPDATA="$(cygpath -w "$OUT0/new/user")" ROLE=host CLASS=Vanguard PARTS=home NEW_PORT=7993 NEW_OUT="$(cygpath -m "$OUT0/new")" JOIN_WAIT=240 timeout 330 "$LOCALAPPDATA/Godot/4.8/Godot_v4.8-stable_win64_console.exe" --path . --resolution 1280x720 -s tests/home_play.gd -- --window-x 40 --window-y 40 > "$OUT0/new/host.log" 2>&1 )
echo "== new Vanguard"; grep -hE "^(PASS|FAIL|DONE)|SCRIPT ERROR" "$OUT0/new/host.log" | cut -c1-230
for f in newcomer like_m first_hour home_play; do rm -f "$PL/tests/$f.gd" "$PL/tests/$f.gd.uid"; done; ls "$PL/tests"; diff -rq "$PL/play_data/persist_galaxy" "$B/persist_galaxy" && diff -rq "$PL/play_data/appdata" "$B/appdata" && echo "SAVE AND SETTINGS UNTOUCHED"; ls "$PL/play_data"; echo PRESSDONE; date
