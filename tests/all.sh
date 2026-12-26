#!/bin/bash
# Runs every rule-test group side by side, eight at a time, slowest first. Usage: tests/all.sh [path to Godot]
# PART=2/4 runs only the second quarter of the groups, JOBS sets how many run at once.
cd "$(dirname "$0")/.." || exit 1
G="${1:-${GODOT:-$PWD/../engine/app/Godot.app/Contents/MacOS/Godot}}"
export G
python3 tools/traps.py || exit 1
e=$("$G" --headless --path . -s tests/run.gd -- none 2>&1 | grep -A1 'Parse Error\|Compile Error')
[ -n "$e" ] && { echo "$e"; exit 1; }
one() {
  o=$(perl -e "alarm ${LIMIT:-120}; exec @ARGV" "$G" --headless --path . -s tests/run.gd -- "$1" 2>&1); c=$?
  case "$o" in *"SCRIPT ERROR"*) c=9;; esac       # an error in the background fails the group, even when every check passes
  echo "== $1 (exit $c)"; echo "$o" | grep -vE "^Godot Engine|^$|backtrace|^ +\[" | awk '!seen[$0]++' | head -30; exit $c
}
export -f one
printf '%s\n' kept vaccineadvice together joint guests breaks later spread newills footmouth shots feed feedbuy scraps feedadvice abroad advice nextdoor raisefeed movemany comoves moves growauto calls raise permits land sides hygsick planmodern rivauto planmodern2 planmodern3 planmodern4 planmodern5 planmodern6 planmodern7 planmodern8 vetauto coauto coill company comoney copeople coaway rivals tight broke hygiene hygrules rivmatter rivacts rivshow rivaway plans plans2 plans3 plans4 plans5 plans6 plans7 plans8 breeds strengths small plantauto plant plantline plantsend plantfever plantold vetmodern quarantine labour surgery beds medicine heat piglets embryo dealer surgeon vetold ears smart autopilot nofreeze autosales lastones outbreak lazy barns solid hands home groups orders finds bosses moving coplot space inspector village diseases sharing climate tech contracts prices goals build growth hunger mothers fathers health selling helpers money away year weather market festival escape catch rescue oldsave fields better worth |
  awk -v p="${PART:-1/1}" 'BEGIN { split(p, a, "/") } NR % a[2] == a[1] % a[2]' |
  xargs -P "${JOBS:-8}" -I{} bash -c 'one {}'
