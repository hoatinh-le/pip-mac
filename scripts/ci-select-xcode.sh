#!/usr/bin/env bash
# CI helper: switch to the newest Xcode 26.x installed on the GitHub runner.
# The project uses Swift 6.2+ build settings (default MainActor isolation), so
# Xcode 16 is too old.
set -euo pipefail
XCODE=$(ls -d /Applications/Xcode_26*.app 2>/dev/null | grep -v -i beta | sort -V | tail -1 || true)
if [ -z "$XCODE" ]; then
  XCODE=$(ls -d /Applications/Xcode_26*.app 2>/dev/null | sort -V | tail -1 || true)
fi
if [ -z "$XCODE" ]; then
  echo "No Xcode 26 on this runner. Installed:"; ls -d /Applications/Xcode*.app
  exit 1
fi
sudo xcode-select -s "$XCODE"
xcodebuild -version
