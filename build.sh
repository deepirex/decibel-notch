#!/bin/bash
# Builds Decibel.app for Apple silicon and Intel Macs.
#   ./build.sh            build into build/
#   ./build.sh --install  also copy it to ~/Applications
#   ./build.sh --release  also zip it as build/Decibel.zip for a GitHub Release
set -euo pipefail
cd "$(dirname "$0")"
APP=build/Decibel.app
rm -rf "$APP" build/obj
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources" build/obj
for arch in arm64 x86_64; do
  swiftc -O -swift-version 5 -target "$arch-apple-macos14" Sources/*.swift -o "build/obj/Decibel-$arch"
done
lipo -create build/obj/Decibel-arm64 build/obj/Decibel-x86_64 -output "$APP/Contents/MacOS/Decibel"
rm -rf build/obj
cp Info.plist "$APP/Contents/"
codesign --force --sign - "$APP"
echo "Built $APP"

case "${1:-}" in
  --install)
    mkdir -p ~/Applications
    pkill -x Decibel 2>/dev/null || true
    rm -rf ~/Applications/Decibel.app
    cp -R "$APP" ~/Applications/
    echo "Installed to ~/Applications/Decibel.app"
    ;;
  --release)
    rm -f build/Decibel.zip
    ditto -c -k --keepParent "$APP" build/Decibel.zip
    echo "Zipped build/Decibel.zip"
    ;;
esac
