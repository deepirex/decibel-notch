#!/bin/bash
# Builds Decibel from source on this Mac and installs it to ~/Applications.
# Usage: curl -fsSL https://raw.githubusercontent.com/deepirex/decibel-notch/main/install.sh | bash
set -euo pipefail

if ! xcrun --find swiftc >/dev/null 2>&1; then
  echo "Decibel needs Apple's Command Line Tools to build."
  echo "Run: xcode-select --install   then run this command again."
  exit 1
fi

TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT
echo "Downloading Decibel..."
git clone --quiet --depth 1 https://github.com/deepirex/decibel-notch.git "$TMP/decibel-notch"
echo "Building (this takes about a minute)..."
"$TMP/decibel-notch/build.sh" --install
open ~/Applications/Decibel.app
echo "Decibel is running. Look for the waveform icon in your menu bar."
