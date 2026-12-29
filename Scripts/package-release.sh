#!/bin/bash
# Produce a Finder-compatible ZIP and check the copy a recipient will extract.
set -euo pipefail
cd "$(dirname "$0")/.."

if [[ "$(uname -s)" != Darwin || "$(uname -m)" != arm64 ]]; then
    echo "Run this script on an Apple Silicon Mac." >&2
    exit 1
fi

/bin/bash Scripts/test.sh
PORGU_REVEAL=0 /bin/bash 'Build Porgu.command'

version=$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' dist/Porgu.app/Contents/Info.plist)
[[ "$version" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || { echo "Invalid version" >&2; exit 1; }
name="Porgu-$version-macOS-arm64.zip"
stage="$(mktemp -d "$PWD/.build/verify.XXXXXX")"
ditto -c -k --sequesterRsrc --keepParent dist/Porgu.app "$stage/$name"
ditto -x -k "$stage/$name" "$stage/unpacked"
app="$stage/unpacked/Porgu.app"
test -x "$app/Contents/MacOS/Porgu"
lipo "$app/Contents/MacOS/Porgu" -verify_arch arm64
codesign --verify --strict --verbose=2 "$app"
icon=$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIconFile' "$app/Contents/Info.plist")
cmp Resources/Porgu.icns "$app/Contents/Resources/$icon"
iconutil -c iconset -o "$stage/Porgu.iconset" "$app/Contents/Resources/$icon"
test -s "$stage/Porgu.iconset/icon_512x512@2x.png"
for file in Models/*.gz; do
    gzip -dc "$file" | cmp - "$app/Contents/Resources/${file%.gz}"
done
mv "$stage/$name" "dist/$name"
cd dist
shasum -a 256 "$name" > SHA256SUMS.txt
shasum -a 256 -c SHA256SUMS.txt
