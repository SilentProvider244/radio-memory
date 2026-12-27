#!/bin/sh
# Builds the mod into dist/radio-memory.
set -e
cd "$(dirname "$0")"
RUSTFLAGS="--remap-path-prefix=$PWD=radio-memory --remap-path-prefix=${CARGO_HOME:-$HOME/.cargo}=cargo --remap-path-prefix=${RUSTUP_HOME:-$HOME/.rustup}=rustup" cargo build --release --locked
rm -rf dist && mkdir -p dist/radio-memory
cp -r "${CARGO_TARGET_DIR:-target}/release/libradio_memory.so" mod.toml icon.svg scripts README.md LICENSE LICENSE-VISE.txt dist/radio-memory/
echo "done: dist/radio-memory"
