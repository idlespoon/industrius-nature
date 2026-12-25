#!/bin/bash
# One look at everything: icons, enemy line-up and a live fight, side by side.
cd "$(dirname "$0")/../.."; G="$LOCALAPPDATA/Godot/4.8/Godot_v4.8-stable_win64_console.exe"; L=tests/results/live; mkdir -p $L
(timeout 100 "$G" --path . --position 40,500 --resolution 200x120 -s res://tools/arms/make_icons.gd 2>&1 | grep -E "ICON|ARM box|SCRIPT ERROR" -A2 | head -16; tools/arms/sheet.sh $L/s2.png 11 140 assets/scifi_runtime/icons/arms/*.png) &
timeout 60 "$G" --path . --position 300,500 --resolution 320x200 -s res://tools/arms/lineup.gd 2>&1 | grep -E "LINEUP|SCRIPT ERROR|ERROR: .*res" -A2 | head -20 &
(T=85 tools/arms/live.sh fight > $L/fight.txt 2>&1; F=(); for c in trooper umbral smith luminar builder; do for k in attack power1 power2 power3; do F+=("$L/arms_fight/${c}_$k.png"); done; done; tools/arms/sheet.sh $L/s1.png 4 460 "${F[@]}"; head -14 $L/fight.txt) & wait
