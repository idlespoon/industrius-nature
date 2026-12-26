#!/bin/bash
# Copies the steps and voices that the game uses out of the NOX SOUND Essentials pack (CC0) into the ignored runtime folder.
#   bash tools/moves/step_sounds.sh "<folder of Essentials_Series_NOX_SOUND>"
# Afterwards open the project once with --import.
S="$1"; cd "$(dirname "$0")/../.."; R=assets/scifi_runtime
take() { # folder below the pack, pattern, target folder, name, most
  local n=0; mkdir -p "$R/$3"
  for f in "$S"/$1/$2; do [ -f "$f" ] || continue; n=$((n+1)); [ $n -gt $5 ] && break; cp -n "$f" "$R/$3/$4_$n.wav"; done
  echo "$3 $4 $n"; }
F=Footsteps_Essentials_NOX_SOUND
ground() { # our name, folder, prefix of the files
  take "$F/Footsteps_$2/Footsteps_$2_Walk" "$3_Walk_*.wav" steps/$1 walk 10
  take "$F/Footsteps_$2/Footsteps_$2_Run" "$3_Run_*.wav" steps/$1 run 10
  take "$F/Footsteps_$2/Footsteps_$2_*" "$3_Jump_Land_*.wav" steps/$1 land 5; }
ground dirt DirtyGround Footsteps_DirtyGround
ground grass Grass "Footsteps*"
ground gravel Gravel "Footsteps*"
ground leaves Leaves Footsteps_Leaves
ground metal Metal Footsteps_MetalV1
ground plate Metal Footsteps_MetalV2
ground mud Mud Footsteps_Mud
ground stone Rock Footsteps_Rock
ground sand Sand Footsteps_Sand
ground snow Snow Footsteps_Snow
ground tile Tile Footsteps_Tile
ground wood Wood Footsteps_Wood
take "$F/Footsteps_Water/Footsteps_Water_Walk" "Footsteps_WaterV1_Walk_*.wav" steps/water walk 10
take "$F/Footsteps_Water/Footsteps_Water_Run" "*_Run_*.wav" steps/water run 10
take "$F/Footsteps_Water/Footsteps_Water_Jump" "*_Jump_Big_*.wav" steps/water land 5
take "$F/Footsteps_Wood/Foley_Wood" "*.wav" steps/wood creak 6
for who in Male:m Female:f; do n=${who%%:*}; k=${who##*:}; for v in 1 2; do B="Voices_Essentials_NOX_SOUND/Voice_Essential_$n"
  take "$B/Voice_${n}_Effort" "*_V${v}_Effort_*.wav" voices/$k$v effort 10
  take "$B/Voice_${n}_Jump_Land" "*_V${v}_Jump_*.wav" voices/$k$v jump 6
  take "$B/Voice_${n}_Jump_Land" "*_V${v}_Land_*.wav" voices/$k$v land 7
  take "$B/Voice_${n}_Breath" "*_V${v}_Breath_Gasp_*.wav" voices/$k$v gasp 5
  take "$B/Voice_${n}_Breath" "*_V${v}_Breath_*[MS]o[du]*_Sequence_*.wav" voices/$k$v breath 4
done; done
