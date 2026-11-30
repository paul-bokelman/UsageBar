#!/bin/zsh
# Build UsageBar (Release, signed with the Apple Development identity) and install it to /Applications, replacing the running copy.
set -euo pipefail

cd "$(dirname "$0")/.."
derived="$(mktemp -d)"
trap 'rm -rf "$derived"' EXIT

xcodebuild build -project UsageBar.xcodeproj -scheme UsageBar -configuration Release \
  -derivedDataPath "$derived" -quiet

osascript -e 'quit app "UsageBar"' 2>/dev/null || true
sleep 1
rm -rf /Applications/UsageBar.app
ditto "$derived/Build/Products/Release/UsageBar.app" /Applications/UsageBar.app
open /Applications/UsageBar.app
echo "Installed /Applications/UsageBar.app"
