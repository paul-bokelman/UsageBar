# UsageBar — Project Overview

A macOS menu bar app that monitors Claude / Codex / Gemini subscription usage. Swift + SwiftUI + AppKit, targeting macOS 26+.
UsageBar was cut from Usage4Claude (MIT) on 2026-11-30 and is developed independently; do not sync with or reference upstream.

## Build & Test

- Unit tests: `swift test` (SwiftPM only tests pure functions, runs in seconds; `Package.swift` uses a sources allowlist — newly extracted pure-function files must be added manually before they're testable)
- Full build: `xcodebuild build -project UsageBar.xcodeproj -scheme UsageBar -configuration Debug` (`.xcodeproj` is the authoritative build; SwiftPM exists only for testing)
- Install: `scripts/install.sh` (Release build → /Applications, restarts the app)

## Architecture Map

- `App/`: entry point, `MenuBarManager` (coordinates UI and data), icon rendering (`MenuBarIconRenderer`/`ShapeIconRenderer`)
- `Services/`: `ClaudeAPIService` (OAuth only), `CodexAPIService` (two-step auth), `GeminiAPIService` (Antigravity's quota endpoint),
  `OAuthTokenCache` (actor: token caching + refresh single-flight), `KeychainManager` (uses UserDefaults in DEBUG!),
  `*OAuth/` (PKCE + local callback server)
- `Models/`: `UserSettings` is the settings facade; accounts/refresh policy/launch-at-login/appearance have been
  split out into `AccountStore`/`SmartRefreshPolicy`/`LaunchAtLoginManager`/`AppearanceManager`
- `Helpers/DataRefreshManager.swift`: scheduled refresh, sleep/wake pausing, Codex's three-tier token refresh chain,
  reset verification. The popover (`UsageDetailView`) observes it directly
- `Views/Settings/`: Settings window with native toolbar tabs (`NSTabViewController`, General + one per provider),
  each a grouped `Form`; thumbnail pickers render the real menu bar icon via `MenuBarIconRenderer.overrides`
- `Helpers/BrandArt.swift`: app icon (dark gauge) and provider badges, drawn in code; the real logos live as SVG
  path data in `Helpers/BrandLogos.swift` (Simple Icons, CC0). After changing the app icon run
  `scripts/make-app-icon.swift` (usage in its header) to regenerate `AppIcon.appiconset`
- Strings: settings views use SwiftUI string literals; older code uses `L.xxx` accessors (`Helpers/LocalizationHelper.swift`) → `Resources/en.lproj/Localizable.strings`. English only
- `Tests/`: SwiftPM test target, only covers pure-function files listed in `Package.swift`'s sources

## Key Conventions

- Commits: English, no emoji, no Co-Authored-By — see `docs/COMMIT_MESSAGE_GUIDELINES.md`
- `CHANGELOG.md` is the technical record. No updater, no release pipeline: personal build, installed locally
- Service-layer public completions must always be called back on the main thread
- `Config/Info.plist` is a static file — edit it directly to change keys
- Outdated docs go into `docs/archive/`, not left in the `docs/` root

## Known Pitfalls

- Signing must stay on the stable "Apple Development" identity (team 5N46YECWA3). Ad-hoc signing makes the
  designated requirement a per-build cdhash, so every reinstall re-prompts for each keychain item

- SwiftUI Canvas's clockwise semantics are the opposite of NSBezierPath's (y-axis points down) — see `docs/SWIFTUI_CANVAS_PATH_DRAWING_GUIDE.md`
- DEBUG builds store credentials in UserDefaults (key prefix `DEBUG_`), separate from Release's Keychain
- Exception: Codex OAuth access_tokens always go to the Keychain (`CodexAccessTokenStore`), in DEBUG too; they are
  reused until expiry so login and launch never spend a refresh_token (#87, #88)
- OAuth refresh_tokens rotate on every renewal — any new token-fetching code path must reuse `OAuthTokenCache`'s single-flight mechanism
- New root-level `.md` files are gitignored by default via `/*.md` — add a `!/filename.md` allowlist entry to track them
