#!/bin/bash
# Copies the voices of a fight out of the NOX SOUND Essentials pack (CC0) into the ignored runtime folder.
#   bash tools/arms/voices.sh "<folder of Essentials_Series_NOX_SOUND>"      then open the project once with --import.
S="$1/Voices_Essentials_NOX_SOUND"; cd "$(dirname "$0")/../.."; R=assets/scifi_runtime/voices
take() { local n=0; mkdir -p "$R/$1"; for f in "$S"/$3; do [ -f "$f" ] || continue; n=$((n+1)); [ $n -gt 8 ] && break; up=$(ffmpeg -hide_banner -nostdin -i "$f" -af volumedetect -f null - 2>&1 | sed -n "s/.*max_volume: -\\([0-9.]*\\) dB.*/\\1/p"); ffmpeg -v error -nostdin -y -i "$f" -af "volume=${up:-3}dB,volume=-3dB" -c:a pcm_s16le "$R/$1/$2_$n.wav"; done; echo "$1 $2 $n"; }
for who in Male:m Female:f; do n=${who%%:*}; k=${who##*:}; for v in 1 2; do B="Voice_Essential_$n/Voice_$n"
  # The women's pack has no short attacks and long efforts, so both sorts of blow share its attacks.
  [ $k = m ] && take $k$v swing "${B}_Attack/*_V${v}_Attack_Short_*.wav" || take $k$v swing "${B}_Attack/*_V${v}_Attack_Mono_*.wav"
  take $k$v strike "${B}_Attack/*_V${v}_Attack_Mono_*.wav"
  take $k$v hurt "${B}_Hit/*_V${v}_Hit_Short_*.wav"
  take $k$v pain "${B}_Pain/*_V${v}_Pain_*.wav"
done; done
