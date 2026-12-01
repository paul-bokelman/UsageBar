# Contributing to UsageBar

Thanks for helping. UsageBar is small on purpose: a menu bar app that shows how much of your AI subscription limits you've used. Contributions that keep it fast, private and native are very welcome.

## Before you start

- **Bugs**: open an [issue](https://github.com/paul-bokelman/UsageBar/issues/new/choose) with your macOS and UsageBar versions (Settings › About) and what you saw. Check the open issues first.
- **Features**: open an issue to discuss it before writing code. A quick "would you take this?" saves both of us a rejected pull request.
- **Small fixes** (typos, obvious bugs, a missing edge case): just send the pull request.
- **Security problems**: please don't open a public issue. Report them privately, see [SECURITY.md](.github/SECURITY.md).

## What fits

UsageBar will take:

- New providers with a real subscription usage limit and a stable way to read it
- Better accuracy, resilience to API changes, fewer requests
- Native, accessible UI that follows the system (light and dark, Dynamic Type where it applies)

It won't take:

- Analytics, telemetry, or any server that isn't the provider's own (or GitHub, for updates)
- Storing credentials anywhere but the Keychain
- Scraping web pages when an API exists, or anything that breaks a provider's terms
- Large dependencies for small features. Sparkle is the only third-party dependency, and that's deliberate

## Development

Requires macOS 26 and Xcode 26.

```bash
git clone https://github.com/paul-bokelman/UsageBar.git
cd UsageBar
open UsageBar.xcodeproj                # or: xcodebuild build -scheme UsageBar -configuration Debug
swift test                             # unit tests for the pure model and parsing code
```

- The Xcode project is the real build. `Package.swift` only exists so `swift test` can run the pure functions; new testable files must be added to its `sources` list.
- Debug builds keep credentials in UserDefaults (prefixed `DEBUG_`) instead of the Keychain, so they never touch your release install's sign-ins.
- Run a Debug build with `-demo -demoPopover` to see the app with sample data and no network. `scripts/render-screenshots.sh` and `scripts/compose-readme-images.sh` regenerate the README images from it; rerun them if you change how the popover or menu bar looks.
- To sign Debug builds with your own team, change the team in Xcode locally and don't commit that change.

## Code guidelines

- **Swift and SwiftUI, native first.** Settings panes are grouped `Form`s; match the existing panes rather than adding custom chrome.
- **Main actor by default** (the project's default isolation). Service completions are called back on the main thread.
- **Tokens:** OAuth refresh tokens rotate on every refresh. Any new code that fetches a token must go through `OAuthTokenCache`'s single-flight refresh, or two callers will burn the same refresh token.
- **Be gentle with provider APIs.** Respect the existing backoff (`UsageFetchBackoffPolicy`) and don't add polling.
- **Strings** are English. Write UI text in sentence case, plainly, and the way macOS writes its own.
- **Tests:** pure logic (parsing, math, policies) gets unit tests in `Tests/`. Keep UI-free code UI-free so it stays testable.
- **Comments** explain why, not what. Keep them current when you change the code they describe.

## Commits

- English, imperative, and specific: `Retry Codex usage once after a 401`, not `fix bug` or `Updated stuff`.
- Subject line under about 72 characters, no type prefix, no emoji. Use the body for the why when it isn't obvious.
- One logical change per commit. Don't mix refactors with behavior changes.

## Pull requests

1. Branch from `main` and keep the pull request focused on one thing.
2. Make sure `swift test` passes and the app builds with no new warnings.
3. Try the change in the running app. For anything visual, add before and after screenshots, in light and dark if it matters.
4. Add a line under `## [Unreleased]` in [CHANGELOG.md](CHANGELOG.md) for user-visible changes.
5. Fill in the pull request template. Reviews aim for a reply within a few days.

By contributing, you agree that your work is released under the project's [MIT License](LICENSE).

## Releases

Maintainers cut releases with `scripts/bump-version.sh` and `scripts/release.sh --publish`. That script signs, notarizes and publishes the DMG, then updates the Sparkle feed (`appcast.xml`). Please don't edit `appcast.xml` or version numbers in pull requests.
