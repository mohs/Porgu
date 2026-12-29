#!/bin/bash
# Builds from the files in this directory only. No package manager or model downloads.
set -euo pipefail
cd "$(dirname "$0")"
if [[ "$(uname -s)" != Darwin ]] || [[ "$(sysctl -n hw.optional.arm64 2>/dev/null)" != 1 ]]; then
    echo "Build Porgu on an Apple Silicon Mac running macOS 14 or newer."
    exit 1
fi
if ! xcode-select -p >/dev/null 2>&1 || ! xcrun --find swiftc >/dev/null 2>&1; then
    echo 'Install Apple’s Command Line Tools with xcode-select --install, then run this script again.'
    exit 1
fi
export MACOSX_DEPLOYMENT_TARGET=14.0
sdk="$(xcrun --sdk macosx --show-sdk-path)"
echo 'Checking the offline models and Apple Silicon engine…'
shasum -a 256 -c Checksums.txt
mkdir -p .build dist
stage="$(mktemp -d "$PWD/.build/package.XXXXXX")"
app="$stage/Porgu.app"
contents="$app/Contents"
resources="$contents/Resources"
mkdir -p "$contents/MacOS" "$resources/Models" "$resources/Licenses"
cp Resources/Info.plist "$contents/"
cp Resources/Porgu.icns "$resources/"
cp Vendor/tinyasr/LICENSE Vendor/tinyasr/LICENSE-EXCEPTION.md Resources/Silero-License.txt \
    Resources/ThirdParty.txt "$resources/Licenses/"
for file in Models/*.gz; do
    gzip -dc "$file" > "$resources/${file%.gz}"
done
echo 'Compiling Porgu…'
xcrun --sdk macosx swiftc -swift-version 5 -O -parse-as-library -module-name Porgu \
    -sdk "$sdk" -target arm64-apple-macosx14.0 -import-objc-header Sources/Bridge.h \
    Sources/*.swift Vendor/arm64/libtinyasr.a \
    -framework SwiftUI -framework AppKit -framework CoreAudio -framework AudioToolbox \
    -framework AVFoundation -framework ApplicationServices -framework Carbon -framework ServiceManagement \
    -Xlinker -dead_strip -o "$contents/MacOS/Porgu"
plutil -lint "$contents/Info.plist"
# A local ad-hoc signature is sufficient for a locally built personal app.
identity="${PORGU_SIGN_IDENTITY:--}"
if [[ "$identity" == '-' ]]; then
    codesign --force --sign - --entitlements Resources/Porgu.entitlements "$app"
else
    codesign --force --sign "$identity" --options runtime --timestamp \
        --entitlements Resources/Porgu.entitlements "$app"
fi
codesign --verify --strict --verbose=2 "$app"
if [[ -e dist/Porgu.app ]]; then
    mv dist/Porgu.app ".build/previous-$(uuidgen).app"
fi
mv "$app" dist/Porgu.app
rmdir "$stage"
echo "Built $PWD/dist/Porgu.app"
echo 'Move Porgu.app to Applications before opening it and granting permissions.'
if [[ "${PORGU_REVEAL:-1}" == 1 ]]; then
    open -R "$PWD/dist/Porgu.app"
fi
