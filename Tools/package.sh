#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
python_bin=${PYTHON:-python3}
if ! "$python_bin" -c 'import ds_store, mac_alias' 2>/dev/null; then
    echo 'Install Tools/packaging-requirements.txt in a Python virtual environment first.' >&2
    exit 1
fi
mkdir -p build/distribution
stage=$(mktemp -d)
cleanup() { /usr/bin/find "$stage" -depth -delete; }
trap cleanup EXIT
clang -Os -Wall -fobjc-arc -framework AppKit Tools/Installer.m -o "$stage/art"
for part in Desk Flow Pair; do
    "$stage/art" "$part" "$stage/$part.tiff"
    "$python_bin" Tools/DiskImage.py "$part" build "$stage/$part.tiff" "build/distribution/LightGauge-$part.dmg"
done
cd build/distribution
shasum -a 256 LightGauge-Desk.dmg LightGauge-Flow.dmg > SHA256SUMS
shasum -a 256 LightGauge-Pair.dmg > LightGauge-Pair.sha256
