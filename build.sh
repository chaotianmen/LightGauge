#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
case "${1:-all}" in all|desk|flow|test) ;; *) echo 'Usage: ./build.sh [all|desk|flow|test]' >&2; exit 2;; esac
target=${1:-all}
mkdir -p build
tmp=$(mktemp -d)
cleanup() { /usr/bin/find "$tmp" -depth -delete; }
trap cleanup EXIT
flags=(-Os -Wall -Wextra -Wno-unused-parameter -fobjc-arc -mmacosx-version-min=14.0)
if [ "$target" = test ]; then
    clang "${flags[@]}" -ISources -framework AppKit -framework IOKit Tests/MetricsTests.m Sources/{Metrics,Settings,Signals,Language,Models}.m -o "$tmp/tests"
    "$tmp/tests"
    exit
fi
clang -Os -fobjc-arc -framework AppKit Tools/Icon.m -o "$tmp/icon"
for part in desk flow; do
    [[ "$target" = all || "$target" = "$part" ]] || continue
    if [ "$part" = desk ]; then name=轻览仪表; english="LightGauge Desk"; exe=LightGaugeDesk; flow=0
    else name=轻览网速; english="LightGauge Flow"; exe=LightGaugeFlow; flow=1; fi
    app="build/$name.app"
    if [ -e "$app" ]; then
        echo "Move the previous $app out of build/ before rebuilding." >&2
        exit 1
    fi
    mkdir -p "$tmp/$part.iconset" "$app/Contents/MacOS" "$app/Contents/Resources"
    "$tmp/icon" "$tmp/$part.iconset" "$part"
    iconutil -c icns "$tmp/$part.iconset" -o "$app/Contents/Resources/AppIcon.icns"
    cat > "$app/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<plist version="1.0"><dict>
<key>CFBundleName</key><string>$name</string>
<key>CFBundleDisplayName</key><string>$name</string>
<key>CFBundleExecutable</key><string>$exe</string>
<key>CFBundleIdentifier</key><string>io.github.lightgauge.$part</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleIconFile</key><string>AppIcon.icns</string>
<key>CFBundleVersion</key><string>2</string>
<key>CFBundleShortVersionString</key><string>1.1.0</string>
<key>CFBundleDevelopmentRegion</key><string>en</string>
<key>CFBundleLocalizations</key><array><string>en</string><string>zh-Hans</string><string>zh-Hant</string></array>
<key>LSMinimumSystemVersion</key><string>14.0</string>
<key>LSUIElement</key><true/>
<key>LSMultipleInstancesProhibited</key><true/>
<key>NSHighResolutionCapable</key><true/>
</dict></plist>
PLIST
    plutil -lint "$app/Contents/Info.plist"
    for lang in en zh-Hans zh-Hant; do
        title=$name
        if [[ "$lang" = en ]]; then title=$english; fi
        folder="$app/Contents/Resources/$lang.lproj"
        mkdir -p "$folder"
        printf '"CFBundleDisplayName" = "%s";\n"CFBundleName" = "%s";\n' "$title" "$title" > "$folder/InfoPlist.strings"
        plutil -lint -s "$folder/InfoPlist.strings"
    done
    extra=()
    if [[ "$part" = desk ]]; then extra=(Sources/Models.m Sources/Signals.m); fi
    clang "${flags[@]}" -arch arm64 -DNETWORK_ONLY="$flow" -Wl,-dead_strip \
        -framework AppKit -framework QuartzCore -framework IOKit -framework ServiceManagement \
        Sources/{Main,View,Metrics,Settings,Language}.m ${extra[@]+"${extra[@]}"} -o "$app/Contents/MacOS/$exe"
    archs=$(lipo -archs "$app/Contents/MacOS/$exe")
    [[ "$archs" = arm64 ]]
    cp LICENSE "$app/Contents/Resources/LICENSE.txt"
    codesign --force --sign - "$app"
    codesign --verify --strict "$app"
    echo "$app"
done
