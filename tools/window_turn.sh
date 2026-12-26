#!/bin/bash
# Runs a command that opens a game window once it is this thread's turn on the shared computer.
# Usage: tools/window_turn.sh <minutes to wait> <command...>
T="/d/Program Files (x86)/Grok/Projects/IN_window_turn"
left=$(( $1 * 6 )); shift
while :; do
	if ! mkdir "$T" 2>/dev/null; then :
	elif wmic process where "name like 'Godot%'" get CommandLine 2>/dev/null | grep -v headless | grep -qi "godot_v"; then rmdir "$T"
	else break; fi
	left=$(( left - 1 ))
	[ $left -le 0 ] && { echo "no window turn"; exit 3; }
	sleep 10
done
echo "vehicles thread, $(date)" > "$T/vehicles.txt"
trap 'rm -f "$T/vehicles.txt"; rmdir "$T"' EXIT
timeout 595 "$@"
