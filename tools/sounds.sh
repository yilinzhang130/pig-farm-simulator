#!/bin/bash
# Makes the game's sounds from the real recordings listed in SOUNDS.md (Mac only: it uses afconvert).
# Usage: tools/sounds.sh <folder with the .ogg recordings, named as in recordings.txt> [path to Godot]
set -e; cd "$(dirname "$0")/.."; IN="$1"; G="${2:-${GODOT:-$PWD/../engine/app/Godot.app/Contents/MacOS/Godot}}"; T="$(mktemp -d)"; mkdir "$T/full" "$T/cut" "$T/game"
cc -O2 tools/clean.c -o "$T/clean" -lm
grep -v '^#' tools/recordings.txt | awk 'NF{print $3}' | sort -u | while read -r s; do afconvert -f WAVE -d LEF32@48000 -c 1 --mix "$IN/$s.ogg" "$T/full/$s.wav"; done
grep -v '^#' tools/recordings.txt | while read -r name kind src rest; do [ -z "$name" ] && continue; printf '%-12s ' "$name"; "$T/clean" "$kind" "$T/full/$src.wav" "$T/cut/$name.wav" $rest; afconvert -f WAVE -d LEI16@32000 -r 127 "$T/cut/$name.wav" "$T/game/$name.wav"; done
"$G" --headless --path . -s tools/bake_sound.gd -- "$T/game" | grep -v '^Godot\|^$'; echo "$T"
