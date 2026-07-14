#!/bin/bash

set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
OUTPUT="${1:-}"
[[ -n "$OUTPUT" ]] || { echo "usage: $0 <output-directory>" >&2; exit 2; }

SDK="$(xcrun --sdk macosx --show-sdk-path)"
KH="$SDK/System/Library/Frameworks/Kernel.framework/Headers"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

[[ -d "$KH" ]] || { echo "missing kernel headers: $KH" >&2; exit 3; }
[[ "$(uname -m)" == "arm64" ]] || { echo "Apple Silicon host required" >&2; exit 4; }

xcrun clang++ -arch arm64e -isysroot "$SDK" -I"$KH" \
  -DKERNEL -DKERNEL_PRIVATE -DDRIVER_PRIVATE -DAPPLE -DNeXT \
  -fno-builtin -fno-common -fapple-kext -mkernel \
  -std=c++17 -fno-rtti -fno-exceptions -fno-stack-protector -O2 \
  -c "$ROOT/src/RegionSpoof.cpp" -o "$TMP/RegionSpoof.o"

xcrun clang -arch arm64e -isysroot "$SDK" -I"$KH" \
  -DKERNEL -DKERNEL_PRIVATE -DAPPLE \
  -fno-builtin -fno-common -fapple-kext -mkernel -O2 \
  -c "$ROOT/src/kmod_info.c" -o "$TMP/kmod_info.o"

xcrun clang++ -arch arm64e -isysroot "$SDK" -nostdlib -fapple-kext \
  -Xlinker -kext -lkmod -lkmodc++ -lcc_kext \
  -o "$TMP/RegionSpoof" "$TMP/RegionSpoof.o" "$TMP/kmod_info.o"

rm -rf "$OUTPUT"
mkdir -p "$OUTPUT/RegionSpoof.kext/Contents/MacOS"
cp "$ROOT/src/Info.plist" "$OUTPUT/RegionSpoof.kext/Contents/Info.plist"
cp "$TMP/RegionSpoof" "$OUTPUT/RegionSpoof.kext/Contents/MacOS/RegionSpoof"
cp "$ROOT/region-kext-load.sh" "$OUTPUT/region-kext-load.sh"
cp "$ROOT/com.local.regionkext.plist" "$OUTPUT/com.local.regionkext.plist"
chmod 755 "$OUTPUT/region-kext-load.sh"
codesign -f -s - "$OUTPUT/RegionSpoof.kext"

plutil -extract CFBundleIdentifier raw -o - "$OUTPUT/RegionSpoof.kext/Contents/Info.plist" | grep -Fx 'com.local.RegionSpoof' >/dev/null
file "$OUTPUT/RegionSpoof.kext/Contents/MacOS/RegionSpoof" | grep -F 'arm64e' >/dev/null
codesign --verify --deep --strict "$OUTPUT/RegionSpoof.kext"
echo "built=$OUTPUT/RegionSpoof.kext"
