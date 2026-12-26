#!/bin/bash
# Usage: tests/look_sheet.sh <name> <columns> <width of each> <pictures...>. Joins pictures of tests/results/look/<name> into one sheet.
cd "$(dirname "$0")/results/look/$1" || exit 1; c=$2; w=$3; shift 3
in=(); f=""; i=0
for p in "$@"; do in+=(-i "$p.png"); f+="[$i]scale=$w:-1[a$i];"; i=$((i+1)); done
l=""; h=$((w*9/16)); for j in $(seq 0 $((i-1))); do f+="[a$j]"; l+="$(( (j%c)*w ))_$(( (j/c)*h ))|"; done
[ $i = 1 ] && ffmpeg -v error -y -i "$1.png" sheet.jpg || ffmpeg -v error -y "${in[@]}" -filter_complex "${f}xstack=inputs=$i:layout=${l%|}:fill=black" -frames:v 1 -q:v 3 sheet.jpg
