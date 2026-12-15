#!/bin/bash
# Builds Decibel.app for Apple silicon and Intel Macs.
#   ./build.sh            build into build/
#   ./build.sh --install  also copy it to ~/Applications
#   ./build.sh --release  also zip it as build/Decibel.zip for a GitHub Release
set -euo pipefail
cd "$(dirname "$0")"
APP=build/Decibel.app
WIDGET="$APP/Contents/PlugIns/DecibelWidget.appex"
rm -rf "$APP" build/obj
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources" "$WIDGET/Contents/MacOS" build/obj
for arch in arm64 x86_64; do
  swiftc -O -swift-version 5 -target "$arch-apple-macos14" \
    Sources/*.swift Shared/*.swift -o "build/obj/Decibel-$arch"
  # The desktop widget, a small extension that lives inside the app. Like Xcode, it starts
  # through NSExtensionMain, which sets up the connection to macOS's widget host.
  swiftc -O -swift-version 5 -target "$arch-apple-macos14" -parse-as-library -application-extension \
    -Xlinker -e -Xlinker _NSExtensionMain \
    Widget/*.swift Shared/*.swift -o "build/obj/DecibelWidget-$arch"
done
lipo -create build/obj/Decibel-arm64 build/obj/Decibel-x86_64 -output "$APP/Contents/MacOS/Decibel"
lipo -create build/obj/DecibelWidget-arm64 build/obj/DecibelWidget-x86_64 -output "$WIDGET/Contents/MacOS/DecibelWidget"
rm -rf build/obj
cp Info.plist "$APP/Contents/"
cp Widget/Info.plist "$WIDGET/Contents/"
# Sign the widget first, then the app around it.
codesign --force --sign - --entitlements Widget/Widget.entitlements "$WIDGET"
codesign --force --sign - "$APP"
echo "Built $APP"

case "${1:-}" in
  --install)
    mkdir -p ~/Applications
    pkill -x Decibel 2>/dev/null || true
    rm -rf ~/Applications/Decibel.app
    cp -R "$APP" ~/Applications/
    # Tell macOS about the widget so it shows up in the widget gallery.
    /System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister -f ~/Applications/Decibel.app >/dev/null 2>&1 || true
    echo "Installed to ~/Applications/Decibel.app"
    ;;
  --release)
    rm -f build/Decibel.zip
    ditto -c -k --keepParent "$APP" build/Decibel.zip
    echo "Zipped build/Decibel.zip"
    ;;
esac
