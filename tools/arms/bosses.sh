#!/bin/bash
# One honest fight per class, one after another. Usage: BOSS=<camp> LEVEL=6 bosses.sh <class> [class ...]
cd "$(dirname "$0")/../.."
for C in "$@"; do
  CLASS=$C SERVER=tests/boss_server.gd WORLD=${WORLD:-galaxy} PORT=${PORT:-28694} T=${T:-240} N2=6 tools/arms/live.sh boss > /dev/null 2>&1
  echo "== $C"; grep "^BOSS" tests/results/live/server.log; grep -h "SCRIPT ERROR" -A3 tests/results/live/server.log tests/results/live/client_boss.log | head -8
  mkdir -p "tests/results/live/boss_$C"; cp tests/results/live/arms_boss/*.png "tests/results/live/boss_$C/"
done
echo ALL DONE
