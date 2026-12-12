#!/bin/bash
# Builds Decibel.app. Pass --install to copy it to ~/Applications.
set -euo pipefail
cd "$(dirname "$0")"
APP=build/Decibel.app
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
swiftc -O -swift-version 5 -target arm64-apple-macos14 Sources/*.swift -o "$APP/Contents/MacOS/Decibel"
cp Info.plist "$APP/Contents/"
codesign --force --sign - "$APP"
echo "Built $APP"
if [[ "${1:-}" == "--install" ]]; then
  mkdir -p ~/Applications
  pkill -x Decibel 2>/dev/null || true
  rm -rf ~/Applications/Decibel.app
  cp -R "$APP" ~/Applications/
  echo "Installed to ~/Applications/Decibel.app"
fi
