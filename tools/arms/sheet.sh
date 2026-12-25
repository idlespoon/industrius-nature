#!/bin/bash
# sheet.sh out.png columns width file [file ...]   Paths are relative to the project.
cd "$(dirname "$0")/../.."
timeout 40 "$LOCALAPPDATA/Godot/4.8/Godot_v4.8-stable_win64_console.exe" --headless --path . -s res://tools/arms/sheet.gd -- "$@" 2>&1 | grep -A2 "SCRIPT ERROR"
