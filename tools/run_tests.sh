#!/bin/bash
# Runs test scripts a few at a time. Usage: tools/run_tests.sh [jobs] [name ...]   (no names = every *_tests.gd)
cd "$(dirname "$0")/.." || exit 1
G="${GODOT:-$LOCALAPPDATA/Godot/4.8/Godot_v4.8-stable_win64_console.exe}"
jobs=${1:-4}; shift
names=("$@"); [ ${#names[@]} -eq 0 ] && names=($(ls tests/run_*_tests.gd tests/run_tests.gd | xargs -n1 basename | sed 's/\.gd$//'))
export L="${LOGS:-tests/results/logs}" # set LOGS to a faster disk when D: is busy
mkdir -p "$L"
one() {
  case "$1" in run_sight_tests|run_clip_tests) export ALL_ART=1;; esac
  timeout "${TEST_TIMEOUT:-100}" "$G" --headless --path . -s "res://tests/$1.gd" > "$L/$1.log" 2>&1
  code=$?
  errs=$(grep -c "SCRIPT ERROR" "$L/$1.log")
  echo "$1 exit=$code script_errors=$errs $(grep -E '^(OK|FAIL|PASS)' "$L/$1.log" | tail -1 | cut -c1-140)"
}
export -f one; export G
printf '%s\n' "${names[@]}" | xargs -P "$jobs" -I{} bash -c 'one {}'
