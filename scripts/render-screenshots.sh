#!/bin/zsh
# Capture README screenshots from a Debug build running in demo mode (sample data, no network).
#
#   scripts/render-screenshots.sh [out-dir]      # default: build/screenshots
#
# Each variant launches the app with `-demo -demoPopover` plus settings overrides on the command
# line (argument domain, so your saved preferences are untouched), then captures the popover window
# and the menu bar item window. Variants: graph (ring/pace) x appearance (dark/light), plus each
# menu bar icon style. Compose them into docs/images with scripts/compose-readme-images.sh.
set -euo pipefail

cd "$(dirname "$0")/.."
out="${1:-build/screenshots}"
mkdir -p "$out"
derived="build/DerivedData-screenshots"

xcodebuild build -project UsageBar.xcodeproj -scheme UsageBar -configuration Debug \
  -derivedDataPath "$derived" -quiet
app="$derived/Build/Products/Debug/UsageBar.app/Contents/MacOS/UsageBar"

# Prints "<popover window id> <menu bar item window id>" for the running demo instance (pid $1)
window_ids() {
  swift - "$1" <<'SWIFT'
import CoreGraphics
let pid = Int(CommandLine.arguments[1])!
let all = CGWindowListCopyWindowInfo([.optionOnScreenOnly], kCGNullWindowID) as! [[String: Any]]
func bounds(_ w: [String: Any]) -> CGRect { CGRect(dictionaryRepresentation: w[kCGWindowBounds as String] as! CFDictionary)! }
guard let popover = all.first(where: { ($0[kCGWindowOwnerPID as String] as? Int) == pid && bounds($0).height > 100 }) else { exit(1) }
let arrowX = bounds(popover).midX
// Menu bar extras are hosted by Control Center; ours is the one the popover hangs from
// (listed without the on-screen flag, so search every window; the newest match is this launch's)
let item = (CGWindowListCopyWindowInfo([.optionAll], kCGNullWindowID) as! [[String: Any]])
  .filter { ($0[kCGWindowOwnerName as String] as? String) == "Control Center" && bounds($0).minY == 0 }
  .filter { bounds($0).minX <= arrowX && arrowX <= bounds($0).maxX }
  .max { ($0[kCGWindowNumber as String] as! Int) < ($1[kCGWindowNumber as String] as! Int) }
print(popover[kCGWindowNumber as String]!, item?[kCGWindowNumber as String] ?? 0)
SWIFT
}

# capture <name> <extra args...>
capture() {
  local name=$1; shift
  pkill -f "$app" 2>/dev/null || true
  sleep 0.5
  "$app" -demo -demoPopover \
    -hiddenLimitTypes '()' -popoverShowsAllLimits YES -showRemainingMode NO \
    -iconDisplayMode percentage_only -iconStyleMode color_translucent -iconShowsPercentage YES -iconRingLayout separate -iconPalette brand \
    -menuBarIconSize medium \
    -graphDisplayType circular "$@" >/dev/null 2>&1 &
  local pid=$!
  sleep 4
  local ids=($(window_ids $pid))
  screencapture -x -o -l "${ids[1]}" "$out/popover-$name.png"
  [[ "${ids[2]}" != 0 ]] && screencapture -x -o -l "${ids[2]}" "$out/menubar-$name.png"
  kill $pid 2>/dev/null || true
  echo "captured $name"
}

capture ring-dark
capture pace-dark -graphDisplayType linear
capture ring-light -AppleInterfaceStyle Light
capture pace-light -graphDisplayType linear -AppleInterfaceStyle Light
capture style-background -iconStyleMode color_with_background
capture style-mono -iconStyleMode monochrome
capture style-both -iconDisplayMode both

echo "Screenshots in $out"
