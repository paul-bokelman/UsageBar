#!/bin/zsh
# Package UsageBar.app as a drag-to-install DMG with a styled window.
#
#   scripts/make-dmg.sh <path/to/UsageBar.app> <output.dmg>
#
# dmgbuild (installed on demand into build/.venv-dmg) writes the Finder window layout directly,
# so no Finder automation permission is needed. The background is scripts/dmg/background.html
# rendered at 1x and 2x with headless Chrome; dmgbuild joins the pair into one HiDPI TIFF.
# macOS 26's Finder ignores dmgbuild's own background bookmark, so the image is built read-write,
# mounted, given a real Foundation bookmark (scripts/dmg/set-background-bookmark.py), then compressed read-only.
# Does not sign or notarize; scripts/release.sh does that with the result.
set -euo pipefail

[[ $# -eq 2 ]] || { echo "usage: $0 <UsageBar.app> <output.dmg>"; exit 1; }
app="${1:A}"
dmg="${2:A}"
[[ -d "$app" ]] || { echo "No app at $app"; exit 1; }

cd "$(dirname "$0")/.."
root="$(pwd)"
venv="$root/build/.venv-dmg"
volume="/Volumes/UsageBar"
chrome="/Applications/Google Chrome.app/Contents/MacOS/Google Chrome"

# The bookmark has to be made at the path users will mount it at
[[ ! -e "$volume" ]] || { echo "$volume is in use; eject it first"; exit 1; }

if [[ ! -x "$venv/bin/dmgbuild" ]]; then
  echo "==> Installing dmgbuild into build/.venv-dmg"
  python3 -m venv "$venv"
  "$venv/bin/pip" install --quiet --disable-pip-version-check dmgbuild
fi

work="$(mktemp -d)"
cleanup() {
  [[ -d "$volume" ]] && hdiutil detach "$volume" -quiet || true
  rm -rf "$work"
}
trap cleanup EXIT

# background.png + background@2x.png
for scale in 1 2; do
  suffix=""; [[ $scale == 2 ]] && suffix="@2x"
  "$chrome" --headless=new --disable-gpu --hide-scrollbars --force-device-scale-factor=$scale \
    --window-size=640,400 --screenshot="$work/background$suffix.png" \
    "file://$root/scripts/dmg/background.html" >/dev/null 2>&1
done

"$venv/bin/dmgbuild" -s scripts/dmg/settings.py \
  -D app="$app" -D background="$work/background.png" \
  -D icon="$app/Contents/Resources/AppIcon.icns" \
  "UsageBar" "$work/rw.dmg" >/dev/null

hdiutil attach "$work/rw.dmg" -nobrowse -noautoopen -mountpoint "$volume" -quiet
"$venv/bin/python" scripts/dmg/set-background-bookmark.py "$volume"
hdiutil detach "$volume" -quiet

mkdir -p "${dmg:h}"
rm -f "$dmg"
hdiutil convert "$work/rw.dmg" -format ULFO -o "$dmg" -quiet
echo "Created $dmg"
