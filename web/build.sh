#!/bin/bash
# Builds the version that plays in a web page. Usage: web/build.sh <Godot> <empty folder for the page>
# Needs Godot's export templates (tools/get_godot.sh <folder> templates).
set -euo pipefail
G="$1"; mkdir -p "$2"; OUT="$(cd "$2" && pwd)"; cd "$(dirname "$0")/.."
T="$(mktemp -d)"; trap 'rm -rf "$T"' EXIT
cp -R LICENSE project.godot export_presets.cfg main.tscn assets scripts tools web "$T/"
[ -z "${TRY:-}" ] || cp "$TRY"/*.gd "$T/scripts/"      # a test build, which plays by itself (web/test)
"$G" --headless --path "$T" -s tools/shrink.gd | grep relief
"$G" --headless --path "$T" --import > /dev/null 2>&1 || true
"$G" --headless --path "$T" --export-release Web "$OUT/index.html" > "$T/said.txt" 2>&1 || { tail -20 "$T/said.txt"; exit 1; }
if grep -E 'ERROR' "$T/said.txt"; then exit 1; fi
"$G" --headless --path "$T" -s tools/licences.gd -- "$OUT/LICENSES.txt" > /dev/null
test -s "$OUT/index.pck"; test -s "$OUT/index.wasm"; test -s "$OUT/LICENSES.txt"
printf '\n\nLETTERS\n\nNoto Sans SC\n\n' >> "$OUT/LICENSES.txt"; cat assets/font/OFL.txt >> "$OUT/LICENSES.txt"
cp web/cover.jpg "$OUT/"; touch "$OUT/.nojekyll"; cp press/covers/social-card-2x1.jpg "$OUT/card.jpg"
# The two big files also lie there packed. The page takes those and falls back on the plain ones.
python3 - "$OUT" <<'P'
import gzip, os, re, sys
o = sys.argv[1]; size = {}
for f in ['index.wasm', 'index.pck']:
    d = gzip.compress(open(os.path.join(o, f), 'rb').read(), 9, mtime=0); open(os.path.join(o, f + '.gz'), 'wb').write(d); size[f] = len(d)
h = open(os.path.join(o, 'index.html'), encoding='utf-8').read(); n = re.sub(r'/\*PACKED\*/\{\}/\*PACKED\*/', repr(size).replace("'", '"'), h)
assert n != h; open(os.path.join(o, 'index.html'), 'w', encoding='utf-8').write(n)
print('first visit: %.1f MB' % ((sum(size.values()) + sum(os.path.getsize(os.path.join(o, f)) for f in os.listdir(o) if f.endswith(('.js', '.html')) or f == 'cover.jpg')) / 1048576))
P
ls -la "$OUT"
