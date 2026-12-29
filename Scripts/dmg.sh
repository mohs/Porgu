#!/bin/bash
# Optional distribution image. Local signing by default. For public distribution,
# use a Developer ID and an existing notarytool Keychain profile on the release Mac.
set -euo pipefail
cd "$(dirname "$0")/.."
if [[ -n "${PORGU_NOTARY_PROFILE:-}" && -z "${PORGU_SIGN_IDENTITY:-}" ]]; then
    echo 'Notarization needs PORGU_SIGN_IDENTITY.' >&2
    exit 1
fi
PORGU_REVEAL=0 /bin/bash 'Build Porgu.command'
stage="$(mktemp -d "$PWD/.build/image.XXXXXX")"
ditto dist/Porgu.app "$stage/Porgu.app"
ln -s /Applications "$stage/Applications"
# Include buildable source and notices with the image.
mkdir "$stage/Source"
for item in Models Vendor/arm64 Vendor/SpeechEngine.h Resources Sources Tests Scripts docs "Build Porgu.command" README.md Checksums.txt; do
    ditto "$item" "$stage/Source/$item"
done
for item in Cargo.toml Cargo.lock include src LICENSE LICENSE-EXCEPTION.md README.md; do
    ditto "Vendor/tinyasr/$item" "$stage/Source/Vendor/tinyasr/$item"
done
image="$PWD/dist/Porgu.dmg"
hdiutil create -volname Porgu -srcfolder "$stage" -format UDZO -ov "$image"
if [[ -n "${PORGU_SIGN_IDENTITY:-}" ]]; then
    codesign --force --timestamp --sign "$PORGU_SIGN_IDENTITY" "$image"
fi
if [[ -n "${PORGU_NOTARY_PROFILE:-}" ]]; then
    xcrun notarytool submit "$image" --keychain-profile "$PORGU_NOTARY_PROFILE" --wait
    xcrun stapler staple "$image"
    xcrun stapler validate "$image"
fi
hdiutil verify "$image"
