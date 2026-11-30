# UsageBar — Project Overview

A macOS menu bar app that monitors Claude / Codex / Gemini subscription usage. Swift + SwiftUI + AppKit, targeting macOS 13+.
UsageBar was cut from Usage4Claude (MIT) on 2026-11-30 and is developed independently; do not sync with or reference upstream.

## Build & Test

- Unit tests: `swift test` (SwiftPM only tests pure functions, runs in seconds; `Package.swift` uses a sources allowlist — newly extracted pure-function files must be added manually before they're testable)
- Full build: `xcodebuild build -project UsageBar.xcodeproj -scheme UsageBar -configuration Debug` (`.xcodeproj` is the authoritative build, ad-hoc signed; SwiftPM exists only for testing). `scripts/build.sh` makes a signed DMG and needs a `UsageBar-CodeSigning` identity
- Localization consistency: `python3 scripts/check_l10n.py` (checks key sync across 7 languages; enforced in CI)

## Architecture Map

- `App/`: entry point, `MenuBarManager` (coordinates UI and data), icon rendering (`MenuBarIconRenderer`/`ShapeIconRenderer`)
- `Services/`: `ClaudeAPIService` (cookie and OAuth dual paths), `CodexAPIService` (two-step auth),
  `OAuthTokenCache` (actor: token caching + refresh single-flight), `KeychainManager` (uses UserDefaults in DEBUG!),
  `*OAuth/` (PKCE + local callback server)
- `Models/`: `UserSettings` is the settings facade; accounts/refresh policy/launch-at-login/appearance have been
  split out into `AccountStore`/`SmartRefreshPolicy`/`LaunchAtLoginManager`/`AppearanceManager`
- `Helpers/DataRefreshManager.swift`: scheduled refresh, Codex's three-tier token refresh chain, reset verification
- Localization: `L.xxx` accessors (`Helpers/LocalizationHelper.swift`) → `Resources/*.lproj/Localizable.strings`;
  new keys must be synced across all 7 languages (de/en/fr/ja/ko/zh-Hans/zh-Hant)
- `Tests/`: SwiftPM test target, only covers pure-function files listed in `Package.swift`'s sources
- `.agents/skills/`: a screenshot-capture skill (capture-usagebar-screenshots)

## Key Conventions

- Commits: English, no emoji, no Co-Authored-By — see `docs/COMMIT_MESSAGE_GUIDELINES.md`
- Releases: `CHANGELOG.md` is the technical record. There is no release pipeline or Sparkle feed yet (automatic
  update checks are off in `Config/Info.plist`)
- Service-layer public completions must always be called back on the main thread
- `Config/Info.plist` is a static file (Xcode's auto-generation mode drops Sparkle keys) — edit it directly to change keys
- Outdated docs go into `docs/archive/`, not left in the `docs/` root

## Known Pitfalls

- SwiftUI Canvas's clockwise semantics are the opposite of NSBezierPath's (y-axis points down) — see `docs/SWIFTUI_CANVAS_PATH_DRAWING_GUIDE.md`
- DEBUG builds store credentials in UserDefaults (key prefix `DEBUG_`), separate from Release's Keychain
- Exception: Codex OAuth access_tokens always go to the Keychain (`CodexAccessTokenStore`), in DEBUG too; they are
  reused until expiry so login, launch and diagnostics never spend a refresh_token (#87, #88)
- OAuth refresh_tokens rotate on every renewal — any new token-fetching code path must reuse `OAuthTokenCache`'s single-flight mechanism
- New root-level `.md` files are gitignored by default via `/*.md` — add a `!/filename.md` allowlist entry to track them
