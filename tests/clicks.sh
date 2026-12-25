#!/bin/bash
# Plays the real game with real clicks. Nineteen parts, five at a time. Each asks for English itself, because the tongue part switches the language that all of them share. Usage: tests/clicks.sh <folder for pictures>
cd "$(dirname "$0")/.." || exit 1
G="${GODOT:-$PWD/../engine/app/Godot.app/Contents/MacOS/Godot}"; T=$(mktemp -d); export OLD_SAVE="${OLD_SAVE:-}"
export G T OUT="$1"
printf '%s\n' reach chief shape grow rivals showers tongue firm boss2 vet plant play barns boss year care old office controls | xargs -P 5 -I{} bash -c 'perl -e "alarm 70; exec @ARGV" "$G" --path . --resolution 1440x860 -- --play=res://tests/clicks.gd --part={} --lang=en --out="$OUT" >"$T/{}" 2>&1'
for p in play controls year boss office old care barns vet plant firm boss2 tongue rivals showers grow chief shape reach; do echo "== $p"; grep -vE '^$|^Godot|^Metal|^Vulkan' "$T/$p" | head -60; done
