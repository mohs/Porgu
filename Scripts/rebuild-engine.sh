#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
export MACOSX_DEPLOYMENT_TARGET=14.0
cargo build --offline --locked --manifest-path Vendor/tinyasr/Cargo.toml --lib \
    --release --target aarch64-apple-darwin --features c-api
cp Vendor/tinyasr/target/aarch64-apple-darwin/release/libtinyasr.a Vendor/arm64/
# Only update the library record. The model digests are pinned independently.
sed '/  Vendor\/arm64\/libtinyasr.a$/d' Checksums.txt > Checksums.tmp
shasum -a 256 Vendor/arm64/libtinyasr.a >> Checksums.tmp
mv Checksums.tmp Checksums.txt
