#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p build/distribution
stage=$(mktemp -d)
cleanup() { /usr/bin/find "$stage" -depth -delete; }
trap cleanup EXIT
for part in Desk Flow; do
    if [[ "$part" == Desk ]]; then name=轻览仪表; else name=轻览网速; fi
    app="build/$name.app"
    [[ "$(lipo -archs "$app/Contents/MacOS/LightGauge$part")" = arm64 ]]
    codesign --verify --strict "$app"
    mkdir "$stage/$part"
    ditto --norsrc --noextattr --noacl "$app" "$stage/$part/$name.app"
    cp LICENSE "$stage/$part/LICENSE.txt"
    ln -s /Applications "$stage/$part/Applications"
    hdiutil create -quiet -volname "$name" -format UDZO -fs HFS+ -srcfolder "$stage/$part" "build/distribution/LightGauge-$part.dmg"
done
cd build/distribution
shasum -a 256 LightGauge-*.dmg > SHA256SUMS
