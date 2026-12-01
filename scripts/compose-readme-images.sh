#!/bin/zsh
# Compose the README images in docs/images from the raw captures of render-screenshots.sh.
#
#   scripts/render-screenshots.sh build/screenshots
#   scripts/compose-readme-images.sh build/screenshots
#
# Lays the captures out in small HTML pages and renders them at 2x with headless Chrome.
set -euo pipefail

cd "$(dirname "$0")/.."
shots="$(cd "${1:-build/screenshots}" && pwd)"
out="$(pwd)/docs/images"
icon="$(pwd)/UsageBar/Resources/Assets.xcassets/AppIcon.appiconset/512.png"
chrome="/Applications/Google Chrome.app/Contents/MacOS/Google Chrome"
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
mkdir -p "$out"

# Shared look: a dark "desktop" washed with the three providers' brand colors
style='
  * { margin: 0; box-sizing: border-box; }
  html, body { background: transparent; font-family: -apple-system, "SF Pro Text", system-ui, sans-serif; }
  .desk {
    position: absolute; inset: 0; border-radius: 22px; overflow: hidden;
    background:
      radial-gradient(60% 80% at 8% 10%, rgba(217,119,87,.55), transparent 70%),
      radial-gradient(55% 75% at 95% 20%, rgba(113,88,226,.55), transparent 70%),
      radial-gradient(70% 70% at 55% 115%, rgba(66,133,244,.50), transparent 70%),
      #0d0d14;
  }
  .menubar {
    position: absolute; left: 0; right: 0; top: 0; height: 33px;
    background: rgba(10,10,16,.45); backdrop-filter: blur(20px);
    display: flex; align-items: center; color: rgba(255,255,255,.92); font-size: 13.5px; font-weight: 500;
  }
  .menubar .app { margin-left: 22px; font-weight: 700; }
  .menubar .menu { margin-left: 18px; opacity: .85; }
  .item { position: absolute; top: 0; height: 33px; }
  .shadow { filter: drop-shadow(0 24px 40px rgba(0,0,0,.45)) drop-shadow(0 2px 6px rgba(0,0,0,.25)); }
'

render() { # render <name> <width> <height>
  "$chrome" --headless=new --disable-gpu --hide-scrollbars --force-device-scale-factor=2 \
    --default-background-color=00000000 --window-size="$2,$3" \
    --screenshot="$out/$1.png" "file://$work/$1.html" >/dev/null 2>&1
  echo "docs/images/$1.png"
}

# Hero: the popover hanging from its menu bar item on a desktop
cat > "$work/hero.html" <<HTML
<style>$style
  .pop { position: absolute; top: 35px; left: 50%; transform: translateX(-50%); width: 896px; }
</style>
<div class="desk">
  <div class="menubar">
    <span class="app">Terminal</span>
    <span class="menu">Shell</span><span class="menu">Edit</span><span class="menu">View</span><span class="menu">Window</span>
  </div>
  <img class="item" src="$shots/menubar-ring-dark.png" style="left: calc(50% - 102px); width: 204px">
  <img class="pop shadow" src="$shots/popover-ring-dark.png">
</div>
HTML
render hero 1040 420

# Pace graph popover, light and dark, floating with a shadow (the hero shows the ring view)
for graph in pace; do
  for theme in dark light; do
    cat > "$work/popover-$graph-$theme.html" <<HTML
<style>$style img { position: absolute; left: 40px; top: 16px; width: 896px; }</style>
<img class="shadow" src="$shots/popover-$graph-$theme.png">
HTML
    render "popover-$graph-$theme" 976 400
  done
done

# Menu bar styles: rings, logos + rings, monochrome
cat > "$work/menubar-styles.html" <<HTML
<style>$style
  .desk { display: flex; flex-direction: column; justify-content: center; gap: 22px; padding: 0 40px; }
  .row { display: flex; align-items: center; gap: 24px; }
  .bar { height: 33px; width: 300px; border-radius: 9px; background: rgba(10,10,16,.55); display: flex; align-items: center; justify-content: center; }
  .bar img { height: 33px; }
  .label { color: rgba(255,255,255,.9); font-size: 15px; font-weight: 600; }
  .label small { display: block; color: rgba(255,255,255,.55); font-weight: 400; font-size: 13px; margin-top: 2px; }
</style>
<div class="desk">
  <div class="row"><div class="bar"><img src="$shots/menubar-ring-dark.png"></div>
    <div class="label">Rings<small>Every limit at a glance, colored by how close it is</small></div></div>
  <div class="row"><div class="bar"><img src="$shots/menubar-style-both.png"></div>
    <div class="label">Logos + rings<small>Grouped per provider</small></div></div>
  <div class="row"><div class="bar"><img src="$shots/menubar-style-mono.png"></div>
    <div class="label">Monochrome<small>Blends in with the rest of the menu bar</small></div></div>
</div>
HTML
render menubar-styles 760 230

cp "$icon" "$out/app-icon.png"
echo "docs/images/app-icon.png"
