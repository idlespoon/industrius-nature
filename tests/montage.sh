#!/bin/bash
cd "$(dirname "$0")/.."
"${GODOT:-$LOCALAPPDATA/Godot/4.8/Godot_v4.8-stable_win64_console.exe}" --headless --path . -s tools/scifi/montage.gd -- "$@" 2>&1 | grep -E "^(SCRIPT )?ERROR" | grep -v StringName
