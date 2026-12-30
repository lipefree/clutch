#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."

options=(-c release --arch arm64 --arch x86_64)
swift build "${options[@]}"
products="$(swift build "${options[@]}" --show-bin-path)"
dist="$PWD/.build/dist"
mkdir -p "$dist"
install -m 755 "$products/Clutch" "$dist/clutch"
cd "$dist"

lipo clutch -verify_arch arm64 x86_64
codesign --force --sign - --identifier io.github.lipefree.clutch clutch
codesign --verify --strict --all-architectures clutch
version="$(./clutch --version)"
archive="clutch-${version#clutch }-macos-universal.tar.gz"
COPYFILE_DISABLE=1 tar --uid 0 --gid 0 --uname root --gname wheel -czf "$archive" clutch
shasum -a 256 "$archive" > "$archive.sha256"
cat "$archive.sha256"
