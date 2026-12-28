#!/usr/bin/env bash
# Baut ein Linux-x86_64-Paket nach build/NeonCrash-linux-x86_64.zip
set -euo pipefail
godot=${1:-godot}
root=$(cd "$(dirname "$0")/.." && pwd)
cd "$root"
mkdir -p build/linux
touch build/.gdignore
"$godot" --headless --editor --path . --quit || "$godot" --headless --editor --path . --quit
"$godot" --headless --path . --export-release 'Linux' "$PWD/build/linux/NeonCrash.x86_64"
chmod +x build/linux/NeonCrash.x86_64
rm -f build/NeonCrash-linux-x86_64.zip
(cd build/linux && zip -q ../NeonCrash-linux-x86_64.zip NeonCrash.x86_64 NeonCrash.pck)
ls -lh build/NeonCrash-linux-x86_64.zip
