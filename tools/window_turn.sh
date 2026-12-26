#!/bin/bash
# Runs a command that opens a game window once it is this thread's turn on the shared computer.
# Usage: tools/window_turn.sh <minutes to wait> <command...>
# TURN=_4 takes the turn kept for this thread, beside those of others. A game somebody plays always goes first.
T="/d/Program Files (x86)/Grok/Projects/IN_window_turn$TURN"
others() { wmic process where "name like 'Godot%'" get CommandLine 2>/dev/null | grep -v headless | grep -i "${TURN:+Industrius_Nature_Play.*}godot\|godot.*${TURN:+Industrius_Nature_Play}"; }
left=$(( $1 * 6 )); shift
while :; do
	if ! mkdir "$T" 2>/dev/null; then :
	elif others | grep -q .; then rmdir "$T"
	else break; fi
	left=$(( left - 1 ))
	[ $left -le 0 ] && { echo "no window turn"; exit 3; }
	sleep 10
done
echo "vehicles thread, $(date)" > "$T/vehicles.txt"
trap 'rm -f "$T/vehicles.txt"; rmdir "$T"' EXIT
timeout 595 "$@"
