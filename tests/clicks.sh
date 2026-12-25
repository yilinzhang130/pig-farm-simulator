#!/bin/bash
# Plays the real game with real clicks. Twenty-two parts, five at a time. All others ask for English themselves, because the tongue part switches the language that all of them share. Usage: tests/clicks.sh <folder for pictures>
cd "$(dirname "$0")/.." || exit 1
G="${GODOT:-$PWD/../engine/app/Godot.app/Contents/MacOS/Godot}"; T=$(mktemp -d); export OLD_SAVE="${OLD_SAVE:-}"
export G T OUT="$1"
one() { l=--lang=en; [ "$1" = tongue ] && l=; perl -e 'alarm 70; exec @ARGV' "$G" --path . --resolution 1440x860 -- --play=res://tests/clicks.gd --part="$1" $l --out="$OUT" >"$T/$1" 2>&1; }; export -f one
printf '%s\n' reach chief shape grow feedplan decide illness rivals showers tongue firm boss2 vet plant play barns boss year care old office controls | xargs -P 5 -n 1 bash -c 'one "$0"'
for p in play controls year boss office old care barns vet plant firm boss2 tongue rivals showers illness decide feedplan grow chief shape reach; do echo "== $p"; grep -vE '^$|^Godot|^Metal|^Vulkan' "$T/$p" | head -60; done
