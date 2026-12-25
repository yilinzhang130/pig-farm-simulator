#!/bin/bash
# Simulated players, eight at a time. Usage: tests/balance.sh [minutes] [seeds]
cd "$(dirname "$0")/.." || exit 1
export G="${GODOT:-$PWD/../engine/app/Godot.app/Contents/MacOS/Godot}" M="${1:-30}"
for b in meishan jinhua min large_white landrace duroc; do for k in ${2:-1}; do echo "$b lazy $k"; echo "$b plain $k"; done; done |
  xargs -P 8 -L1 bash -c 'perl -e "alarm 280; exec @ARGV" "$G" --headless --path . -s tests/balance.gd -- $0 $1 $M $2 2>&1 | grep "goals at\|missed\|SCRIPT ERROR" | head -12' | sort
