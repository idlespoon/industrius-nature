# Puts IN_SciFi into M's playable copy. Save backed up first, old build kept beside it.
PLAY=${PLAY:-Industrius_Nature_Play}; PREV=${PREV:-Industrius_Nature_Previous}; SAVES=${SAVES:-Industrius_Nature_Saves}; echo "into $PLAY"
P="/d/Program Files (x86)/Grok/Projects"; W='D:\Program Files (x86)\Grok\Projects'
playing() { powershell -NoProfile -Command "@(Get-CimInstance Win32_Process -Filter \"Name like 'Godot%'\" | ? { \$_.CommandLine -match '$PLAY' }).Count" | tr -d '\r'; }
[ "$(playing)" = 0 ] || { echo "M PLAYS"; exit 1; }
B="$P/$SAVES/$(date +%F_%H%M)"; mkdir -p "$B" || exit 1
cp -rp "$P/$PLAY/play_data/persist_galaxy" "$P/$PLAY/play_data/appdata" "$B/" || exit 1
diff -rq "$P/$PLAY/play_data/persist_galaxy" "$B/persist_galaxy" && echo "BACKUP $B"
export MSYS2_ARG_CONV_EXCL='*'
robocopy "$W\\$PLAY" "$W\\$PREV" /MIR /MT:8 /XD play_data /NFL /NDL /NP /R:1 /W:1 > "$TEMP/robo_prev.txt" 2>&1; grep -E "Files :|FAILED" "$TEMP/robo_prev.txt"
[ "$(playing)" = 0 ] || { echo "M PLAYS"; exit 1; }
robocopy "$W\\IN_SciFi" "$W\\$PLAY" /E /MT:4 /XD .git tests docs play_data dist /XF *.zip *.log /NFL /NDL /NP /R:1 /W:1 > "$TEMP/robo.txt" 2>&1; grep -E "Files :|FAILED" "$TEMP/robo.txt"
unset MSYS2_ARG_CONV_EXCL
cd "$P/IN_SciFi"
git diff --name-only --diff-filter=D 51a26b47 HEAD | grep -v "^tests/\|^docs/" | while read -r f; do [ -f "../$PLAY/$f" ] && [ ! -e "$f" ] && rm "../$PLAY/$f" && echo "old file removed: $f"; done
cp ../IN_QA_Play/tests/results/route/Play_Voidstead.bat ../IN_QA_Play/tests/results/route/Play_Voidstead.ps1 ../IN_QA_Play/tests/results/route/Voidstead_test_route.md "../$PLAY/"
for f in $(git ls-files '*.gd' '*.tscn' '*.gdshader' '*.txt' project.godot | grep -v "^tests/\|^docs/"); do cmp -s "$f" "../$PLAY/$f" || echo "differs $f"; done | head
diff -rq "$P/$PLAY/play_data/persist_galaxy" "$B/persist_galaxy" && echo "SAVE UNTOUCHED"
rm -rf "$P/$PLAY/play_data/msave_check"; cp -rp "$B/persist_galaxy" "$P/$PLAY/play_data/msave_check"
. tests/turn.sh; TURN_WAIT=600 take_turn || echo "NO TURN"
for l in Play_Galaxy.ps1 Play_Voidstead.ps1; do echo "== $l"; timeout 400 powershell -NoProfile -ExecutionPolicy Bypass -File "$(cygpath -w "$P/IN_SciFi/tests/launch_check.ps1")" -p "$W\\$PLAY" -file $l -Saves msave_check; done
grep -hE "SCRIPT|Failed" "$P/$PLAY/play_data/"*.log | head
rm -rf "$P/$PLAY/play_data/msave_check"
diff -rq "$P/$PLAY/play_data/persist_galaxy" "$B/persist_galaxy" && echo "SAVE STILL UNTOUCHED"; date; echo FINALDONE
