#!/bin/bash
# Builds BusyLight.app and installs it into /Applications.
set -euo pipefail
cd "$(dirname "$0")/.."

/opt/homebrew/bin/xcodegen generate

DERIVED_DATA="$(mktemp -d)"
/usr/bin/xcodebuild -project BusyLight.xcodeproj -scheme BusyLight -configuration Release \
  -derivedDataPath "$DERIVED_DATA" build

rm -rf "/Applications/BusyLight.app"
cp -R "$DERIVED_DATA/Build/Products/Release/BusyLight.app" /Applications/
rm -rf "$DERIVED_DATA"

echo "Installed /Applications/BusyLight.app"
