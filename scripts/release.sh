#!/bin/zsh
# Build, sign, notarize and package UsageBar for public download, and publish it.
#
#   scripts/release.sh            # build/UsageBar.dmg: Developer ID signed, notarized, stapled
#   scripts/release.sh --publish  # also: tag v<version>, GitHub release with the DMG, appcast.xml
#
# Start a version with scripts/bump-version.sh, write docs/release-notes/<version>.md, commit,
# then publish. Needs, once per machine:
#   - a "Developer ID Application" identity for the team below in the login keychain
#   - a notarytool keychain profile named "usagebar-notary":
#       xcrun notarytool store-credentials usagebar-notary --key AuthKey_XXXX.p8 --key-id XXXX --issuer <issuer-id>
#   - Sparkle's EdDSA private key in the login keychain (its generate_keys; the public half is
#     SUPublicEDKey in Config/Info.plist). Without the same key, installed copies reject updates.
#
# Local installs (scripts/install.sh) keep using the Apple Development identity; only this script
# signs with Developer ID, and it also turns on the hardened runtime, which notarization requires.
set -euo pipefail

cd "$(dirname "$0")/.."

team="5SC3H4C82Q"
identity="Developer ID Application"
profile="usagebar-notary"
publish=false
[[ "${1:-}" == "--publish" ]] && publish=true

version="$(awk -F' = |;' '/MARKETING_VERSION = / { print $2; exit }' UsageBar.xcodeproj/project.pbxproj)"
notes="docs/release-notes/$version.md"

if $publish; then
  [[ -z "$(git status --porcelain)" ]] || { echo "Working tree is dirty; commit first"; exit 1; }
  [[ "$(git branch --show-current)" == main ]] || { echo "Publish from main"; exit 1; }
  ! git rev-parse "v$version" >/dev/null 2>&1 || { echo "v$version is already tagged; run scripts/bump-version.sh"; exit 1; }
  [[ -f "$notes" ]] || { echo "Missing $notes"; exit 1; }
fi

out="build/release"
derived="build/DerivedData-release"
rm -rf "$out"
mkdir -p "$out"
dmg="build/UsageBar.dmg"

echo "==> Building UsageBar $version"
xcodebuild build -project UsageBar.xcodeproj -scheme UsageBar -configuration Release \
  -derivedDataPath "$derived" -quiet \
  DEVELOPMENT_TEAM="$team" CODE_SIGN_STYLE=Manual CODE_SIGN_IDENTITY="$identity" \
  ENABLE_HARDENED_RUNTIME=YES CODE_SIGN_INJECT_BASE_ENTITLEMENTS=NO OTHER_CODE_SIGN_FLAGS="--timestamp"
app="$out/UsageBar.app"
ditto "$derived/Build/Products/Release/UsageBar.app" "$app"

# Sparkle's helpers keep Sparkle's own signature through `xcodebuild build`; notarization needs
# them signed with our Developer ID and a timestamp, innermost first, then the app again with
# its (already expanded) entitlements
sparkle="$app/Contents/Frameworks/Sparkle.framework/Versions/B"
sign() { codesign --force --sign "$identity" --options runtime --timestamp "$@"; }
sign "$sparkle/XPCServices/Installer.xpc"
sign --preserve-metadata=entitlements "$sparkle/XPCServices/Downloader.xpc"
sign "$sparkle/Autoupdate"
sign "$sparkle/Updater.app"
sign "$app/Contents/Frameworks/Sparkle.framework"
codesign -d --entitlements - --xml "$app" > "$out/entitlements.plist" 2>/dev/null
sign --entitlements "$out/entitlements.plist" "$app"
codesign --verify --deep --strict "$app"

notarize() { # notarize <file>: submit, wait, print Apple's log and stop on rejection
  local result id notary_status
  result="$(xcrun notarytool submit "$1" --keychain-profile "$profile" --wait --output-format json)"
  id="$(echo "$result" | plutil -extract id raw -)"
  notary_status="$(echo "$result" | plutil -extract status raw -)"
  if [[ "$notary_status" != "Accepted" ]]; then
    xcrun notarytool log "$id" --keychain-profile "$profile"
    echo "Notarization of $1: $notary_status"
    exit 1
  fi
  echo "    accepted ($id)"
}

echo "==> Notarizing the app"
ditto -c -k --keepParent "$app" "$out/UsageBar.zip"
notarize "$out/UsageBar.zip"
xcrun stapler staple -q "$app"

echo "==> Packaging $dmg"
rm -f "$dmg"
scripts/make-dmg.sh "$app" "$dmg"
codesign --sign "$identity" --timestamp "$dmg"

echo "==> Notarizing the DMG"
notarize "$dmg"
xcrun stapler staple -q "$dmg"
spctl --assess --type open --context context:primary-signature "$dmg"
spctl --assess --type execute "$app"

echo "==> Signing for Sparkle"
sign_update="$derived/SourcePackages/artifacts/sparkle/Sparkle/bin/sign_update"
signature="$("$sign_update" "$dmg")"
echo "    $signature"
shasum -a 256 "$dmg"

if $publish; then
  echo "==> Publishing v$version"
  git tag "v$version"
  git push origin "v$version"
  gh release create "v$version" "$dmg" --title "UsageBar $version" --notes-file "$notes"

  # The feed goes live last, once the DMG it points to is downloadable
  scripts/update-appcast.py "$version" "$dmg" "$signature" "$notes"
  git add appcast.xml
  git commit -m "Publish $version to the update feed"
  git push origin main
fi

echo "Done: $dmg"
