#!/usr/bin/env bash
# Cuts three recorded vehicle sounds out of the Sonniss and private libraries of the main project folder.
# The results are licensed for the game but must not be published, so they go into an ignored folder.
# Without them the game uses the made ones in art/vehicles/sounds. Usage: tools/cut_vehicle_sounds.sh [main project folder]
cd "$(dirname "$0")/.."
MAIN="${1:-../IN}"
OUT=assets/scifi_runtime/vehicles/sounds
CARS="$MAIN/assets/audio_private/sfx/vehicles"
BOAT="$MAIN/assets/sounds/sonniss_gdc2026_inbox/Epic Stock Media - Public Spaces - Basic Transportation Sounds/BOATMotr_Diesel Engine Boat Idle Steady Rpm Hum Motor Mic One 01_ESM_CPS.wav"
mkdir -p "$OUT"
# A loop: the last part of the cut fades into what came before its start.
loop() { # name, file, start, seconds, mean level
	local fade=0.5 to at
	at=$(awk "BEGIN{print $3-$fade}"); to=$(awk "BEGIN{print $4-$fade}")
	ffmpeg -y -loglevel error -i "$2" -filter_complex "[0]aformat=channel_layouts=mono,aresample=32000,asplit[a][b];[a]atrim=$3:$(awk "BEGIN{print $3+$4}"),asetpts=PTS-STARTPTS[m];[b]atrim=$at:$3,asetpts=PTS-STARTPTS[h];[m][h]acrossfade=d=$fade:c1=tri:c2=tri,$5" -c:a pcm_s16le "$OUT/$1.wav"
}
loop skid "$CARS/VEHSkid_Tire_Skids_on_Gravel_15_06_SNDBTS_CRS-MMM.wav" 25 2 "volume=-3dB"
loop engine_boat "$BOAT" 6 5 "volume=0dB"
ffmpeg -y -loglevel error -ss 1.72 -t 0.7 -i "$CARS/VEHDoor_Car_Foley_Car_Door_Open_and_Close_Exterior_04_Perspective_A_SNDB.wav" -af "aformat=channel_layouts=mono,volume=5dB,alimiter=limit=0.9,afade=out:st=0.5:d=0.2,aresample=32000" -c:a pcm_s16le "$OUT/door.wav"
