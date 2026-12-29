#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p .build/Models .build/ModuleCache
export CLANG_MODULE_CACHE_PATH="$PWD/.build/ModuleCache"
case "$(uname -s)" in
    Darwin)
        flags=(-target arm64-apple-macosx14.0 -sdk "$(xcrun --sdk macosx --show-sdk-path)")
        library=Vendor/arm64/libtinyasr.a
        # A syntax-only parse cannot detect unavailable SwiftUI macros or broken bindings.
        xcrun --sdk macosx swiftc -swift-version 5 "${flags[@]}" -typecheck -parse-as-library \
            -module-name Porgu -import-objc-header Sources/Bridge.h Sources/*.swift
        ;;
    Linux)
        flags=()
        cargo build --manifest-path Vendor/tinyasr/Cargo.toml --release --offline --locked --lib --features c-api
        library=Vendor/tinyasr/target/release/libtinyasr.a
        ;;
    *) echo "Unsupported platform"; exit 1;;
esac
shasum -a 256 -c Checksums.txt
for model in Models/*.gz; do gzip -dc "$model" > ".build/${model%.gz}"; done
swiftc -frontend -parse Sources/*.swift
swiftc -swift-version 5 "${flags[@]}" -import-objc-header Sources/Bridge.h \
    Sources/Recognition.swift Sources/Shortcut.swift Sources/InsertionPolicy.swift Tests/*.swift "$library" -o .build/test
.build/test .build/Models Tests/Fixtures/en.pcm Tests/Fixtures/fa.pcm

# The web test owns a temporary window and clipboard on the disposable CI desktop.
if [[ "$(uname -s)" == Darwin && "${RUNNER_ENVIRONMENT:-}" == github-hosted ]]; then
    swiftc -swift-version 5 "${flags[@]}" -parse-as-library Sources/Shortcut.swift \
        Sources/ShortcutCapture.swift Sources/Hotkey.swift Tests/macOS/ShortcutInputTests.swift \
        -framework Carbon -o .build/shortcut-test
    .build/shortcut-test
    swiftc -swift-version 5 "${flags[@]}" -parse-as-library -import-objc-header Sources/Bridge.h \
        Sources/Recognition.swift Sources/InsertionPolicy.swift Sources/TextInsertion.swift \
        Tests/macOS/WebPasteTests.swift "$library" -framework WebKit -o .build/web-test
    .build/web-test
fi
