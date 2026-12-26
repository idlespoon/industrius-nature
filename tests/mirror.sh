#!/bin/bash
# Usage: tests/mirror.sh <command...>. Brings the copy on the fast disk up to date with this folder and runs a command there.
cd "$(dirname "$0")/.."; M=/c/Users/Michael/AppData/Local/Temp/in_origins_mirror
for d in game net scenes tests updates; do
  X=(); [ $d = tests ] && X=(/XD "$(cygpath -w "$PWD/tests/results")" "$(cygpath -w "$M/tests/results")")
  MSYS_NO_PATHCONV=1 robocopy "$(cygpath -w "$PWD/$d")" "$(cygpath -w "$M/$d")" /MIR /R:1 /W:1 /NFL /NDL /NP /NJH /NJS "${X[@]}" > /dev/null
done
for d in art items world tools; do
  MSYS_NO_PATHCONV=1 robocopy "$(cygpath -w "$PWD/$d")" "$(cygpath -w "$M/$d")" /E /XO /R:1 /W:1 /NFL /NDL /NP /NJH /NJS > /dev/null
done
cp project.godot "$M/"; mkdir -p "$M/tests/results"; cd "$M" && "$@"
