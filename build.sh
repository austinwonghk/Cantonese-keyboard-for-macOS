#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
[[ "$(uname -s)" == Darwin ]] || { echo 'Requires macOS.' >&2; exit 1; }
arch="$(uname -m)"
[[ "$arch" == arm64 || "$arch" == x86_64 ]] || exit 1
major="$(sw_vers -productVersion | cut -d. -f1)"
(( major >= 15 )) || { echo 'Requires macOS 15 or later.' >&2; exit 1; }
/usr/bin/xcode-select -p >/dev/null 2>&1 || { echo 'Install Command Line Tools: xcode-select --install' >&2; exit 1; }
output="${1:-$PWD/build}"
mkdir -p "$output"
output="$(cd "$output" && pwd)"
app="$output/GoogleCantonese.app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
cp Sources/Info.plist "$app/Contents/Info.plist"
cp Resources/CantoneseV3.tiff "$app/Contents/Resources/"
/usr/bin/plutil -lint "$app/Contents/Info.plist"
/usr/bin/xcrun --sdk macosx clang -arch "$arch" -mmacosx-version-min=15.0 -O2 -fobjc-arc -fblocks -Wall -framework Cocoa -framework InputMethodKit Sources/main.m -o "$app/Contents/MacOS/GoogleCantonese"
/usr/bin/xcrun --sdk macosx clang -arch "$arch" -mmacosx-version-min=15.0 -fobjc-arc -framework Foundation -framework Carbon tools/register.m -o "$output/register"
/usr/bin/codesign --force --sign - "$app"
/usr/bin/codesign --verify --strict "$app"
echo "Built $app"
