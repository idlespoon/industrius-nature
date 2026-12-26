#!/bin/bash
# Usage: tests/homes.sh <first port> <class>... Plays the opening missions of several classes side by side, without a window.
# Files of the runs are in tests/results/new_<class>. PARTS=home leaves out the flight to Mara.
export CLASS_HOMES="${CLASS_HOMES-all}"
cd "$(dirname "$0")/.."; port=$1; shift
for class in "$@"; do
  name=$(echo "$class" | tr 'A-Z' 'a-z')
  ( HEADLESS_PLAY=1 SCRIPT=home_play CLASS="$class" LIMIT=${LIMIT:-420} tests/newcomer.sh $port "$name" ${PARTS:-home,word} 2>&1 | grep -v "freeze of" | cut -c1-330 > "tests/results/play_$name.txt" ) &
  port=$((port + 2)); sleep ${APART:-12}
done; wait
for class in "$@"; do name=$(echo "$class" | tr 'A-Z' 'a-z'); echo "######## $class"; grep -vE "axe and pickaxe|fps|WARNING|instances were leaked" "tests/results/play_$name.txt"; done
