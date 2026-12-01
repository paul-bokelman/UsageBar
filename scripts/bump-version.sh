#!/bin/zsh
# Start a new version: sets MARKETING_VERSION, dates the CHANGELOG's Unreleased section and
# creates the release notes file the updater and GitHub release show.
#
#   scripts/bump-version.sh patch|minor|major|<x.y.z>
#
# Versions are semantic (major.minor.patch). MARKETING_VERSION in the Xcode project is the single
# source: CFBundleShortVersionString and CFBundleVersion both follow it, Sparkle compares it, and
# release.sh tags the release v<version>. Then: write docs/release-notes/<version>.md, commit, and
# run scripts/release.sh --publish.
set -euo pipefail

cd "$(dirname "$0")/.."
project="UsageBar.xcodeproj/project.pbxproj"

current="$(awk -F' = |;' '/MARKETING_VERSION = / { print $2; exit }' "$project")"
IFS=. read -r major minor patch <<< "$current"

case "${1:-}" in
  major) next="$((major + 1)).0.0" ;;
  minor) next="$major.$((minor + 1)).0" ;;
  patch) next="$major.$minor.$((patch + 1))" ;;
  <->.<->.<->) next="$1" ;;
  *) echo "usage: $0 patch|minor|major|<x.y.z>   (current: $current)"; exit 1 ;;
esac

sed -i '' "s/MARKETING_VERSION = $current;/MARKETING_VERSION = $next;/g" "$project"

# "## [Unreleased]" becomes this version, with a fresh empty Unreleased section above it
if grep -q '^## \[Unreleased\]' CHANGELOG.md; then
  sed -i '' "s/^## \[Unreleased\]$/## [Unreleased]\\
\\
## [$next] - $(date +%Y-%m-%d)/" CHANGELOG.md
fi

notes="docs/release-notes/$next.md"
if [[ ! -f "$notes" ]]; then
  mkdir -p docs/release-notes
  cat > "$notes" <<EOF
<!-- What's new in $next, for people using UsageBar. Shown in the update window and on the GitHub release. -->

### New

### Fixed
EOF
fi

echo "$current -> $next. Write $notes, commit, then run scripts/release.sh --publish"
