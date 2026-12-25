#!/bin/bash
# Fetches Godot for Linux from its official releases and checks it. Usage: tools/get_godot.sh <folder> [templates]
set -euo pipefail
V="${GODOT_VERSION:-4.8-stable}"; B="https://github.com/godotengine/godot/releases/download/$V"
mkdir -p "$1"; cd "$1"
files=("Godot_v${V}_linux.x86_64.zip"); [ "${2:-}" = templates ] && files+=("Godot_v${V}_export_templates.tpz")
curl -fsSL --retry 3 -O "$B/SHA512-SUMS.txt"
for f in "${files[@]}"; do curl -fsSL --retry 3 -O "$B/$f"; grep " $f\$" SHA512-SUMS.txt | sha512sum -c -; done
unzip -q -o "${files[0]}"; mv "Godot_v${V}_linux.x86_64" godot; chmod +x godot
if [ "${2:-}" = templates ]; then
  T="$HOME/.local/share/godot/export_templates/${V/-/.}"; mkdir -p "$T"; unzip -q -o "${files[1]}" -d unpacked; mv unpacked/templates/* "$T/"; rm -r unpacked "${files[1]}"
fi
./godot --headless --version
