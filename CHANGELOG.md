# Changelog

All notable changes to UsageBar are documented here. The format follows
[Keep a Changelog](https://keepachangelog.com/en/1.0.0/) and the project uses
[Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

## [1.2.1] - 2026-12-17

## [1.2.1] - 2026-12-17

### Fixed
- Claude reset times sent without fractional seconds (`2026-12-20T17:00:00+00:00`) parse again instead of showing as unknown. Both `UsageResponse` date paths share `parseResetDate`, which falls back to the plain internet date-time format.

## [1.2.0] - 2026-12-14

### Added
- **Sign in again from Settings.** When a provider rejects the current account, its row shows "Session expired" with a refresh button that opens the browser sign-in (Antigravity for Gemini). Claude and Codex account menus always offer Sign In Again. `DataRefreshManager.needsSignIn` tracks which providers need it.

### Changed
- The popover's expired Claude session offers Sign In Again, which opens the browser sign-in directly instead of Settings.

### Fixed
- Signing in again to a Claude account updates it in place, keeping its name and position, instead of removing and re-adding it.

## [1.1.0] - 2026-12-02

### Added
- **Merged ring layouts.** A provider's 5-hour and weekly limits can share one icon: Two Rings (weekly on an inner ring) or Ring + Pie (weekly fills the middle as a pie). Each 5-hour/weekly pair merges (Gemini and Antigravity's Claude/GPT pool separately); other limits keep their own icons. Merged icons carry no number. `RingPairing` holds the pairing logic, covered by tests.
- **Show percentage** switch: hides the number inside each metric icon.
- **Colors per provider:** Brand (default; each provider's company colors), Classic (the original palette) or Custom. Custom puts a color dot beside each limit; clicking it opens a popover with the system color picker, a hex field and Reset to Brand. Brand and custom colors take one base color per limit and derive deeper 70% and 90% shades from it (`LimitColorMath`, tested); colors apply to the menu bar, popover rings, pace graph and Settings glyphs.

### Changed
- Menu bar Style, Show, Layout and Show percentage, and the popover's Graph, Weekdays only, Show remaining and Include hidden limits, are set per provider in its own Settings tab (`ProviderPreferences`, stored as `providerPreferences`). The old global keys seed every provider once and are removed (only saved values migrate, not launch arguments). Show remaining flips one provider at a time, in the popover and the menu bar. Size stays global. Providers set to Logo each show their own logo, and monochrome icons beside colored ones are drawn in the menu bar's text color.
- Connected provider tabs use a compact header row and scroll within a fixed height.

### Removed
- The credit line in Settings › About (the README keeps it), per-file author headers, and `docs/archive/`.

## [1.0.0] - 2026-11-30

First public release.

### Added
- **Updates through Sparkle 2.** Daily background checks against `appcast.xml` on main (EdDSA-signed, `SUPublicEDKey` in Info.plist); sandboxed install through Sparkle's Installer XPC service (`SUEnableInstallerLauncherService` plus the `-spks`/`-spki` mach-lookup exceptions). Scheduled finds use gentle reminders: no window over other apps, a dot on the popover's gear that opens About instead. `AppUpdater` wraps the controller for SwiftUI.
- **About tab** in Settings: app icon and version, update status with Check Now / Install Update, automatic check and install switches, links (GitHub, release notes, issues) and credits.
- **Public distribution.** `scripts/release.sh` builds with Developer ID (Wool Social LLC, 5SC3H4C82Q), hardened runtime and no `get-task-allow`, notarizes and staples the app and the DMG, signs the DMG for Sparkle, and with `--publish` tags, creates the GitHub release and updates the appcast. `scripts/make-dmg.sh` builds the drag-to-Applications DMG. `scripts/bump-version.sh` starts a version: `MARKETING_VERSION`, this changelog and `docs/release-notes/<version>.md` (user-facing notes shown by Sparkle and GitHub).
- Demo mode for Debug builds (`-demo`, `-demoPopover`): fixed sample data for all three providers, no network. `scripts/render-screenshots.sh` and `scripts/compose-readme-images.sh` regenerate the README images from it.
- **Google Gemini provider, backed by Antigravity.** Reads `aicode.googleapis.com/v1alpha/remote:getUserQuotaSummary`, the quota Antigravity shows: Gemini models (5-hour and weekly) and Claude/GPT models (5-hour and weekly). UsageBar reuses the Google sign-in Antigravity stores in the login keychain (service `gemini`, account `antigravity`); since Antigravity rarely writes refreshed tokens back, UsageBar refreshes the access token itself with Antigravity's installed-app OAuth client, discovered at runtime from the installed Antigravity binary rather than shipped. Google doesn't rotate these refresh tokens, so Antigravity stays signed in. Gemini connects automatically on launch when Antigravity is signed in; removing the account stops that until it is connected again from Settings.
- Gemini gets its own warm palette (rose 5-hour ring, amber dashed weekly ring), a code-drawn sparkle brand mark, a popover column and pace graph support. Antigravity's Claude/GPT limits use a lime palette and appear in smart mode once they have been used, or in custom mode when selected.
- An earlier approach (embedded Google sign-in plus a hidden gemini.google.com/usage page) was dropped before release: Google's sign-in was unreliable in an embedded browser.
- The popover and menu bar icon now support any number of providers (one column / icon group per configured provider) instead of exactly Claude + Codex.

### Changed
- **Settings redesigned**: native icon-only toolbar tabs (General plus one per provider) that resize the window to each pane without a crossfade, grouped forms, and changes that apply instantly. General scrolls past 620pt so the window fits small screens.
  - General: a live menu bar preview, thumbnail pickers that render the real icon in each style and content option, a size slider, popover graph thumbnails, one Refresh menu (Automatically or a fixed interval), Open at Login, and Restore Defaults.
  - Each provider pane: brand header with the signed-in account, a switch per limit with its live glyph and percentage, and account rows (switch, rename inline, copy organization ID, remove, add).
- Limit visibility is now a per-limit switch instead of the smart/custom display modes. Every limit with data shows unless switched off, so new providers need no setup. Existing custom selections migrate. "Include hidden limits" replaces "custom display applies to menu bar only". Custom mode's 0% placeholder icons are gone.
- Minimum macOS is now 26.
- Builds are signed with the Apple Development identity instead of ad hoc, so keychain "Always Allow" survives reinstalls.
- Launching the app again while it runs opens Settings.
- New artwork, drawn in code: the app icon is a glowing gauge on a dark squircle (after the system dark icon style). Claude, Codex and Gemini use their real logos (Claude's spark, OpenAI's knot for Codex, on OpenAI purple, Gemini's sparkle) in white on each brand's color, plus bare glyphs for the monochrome menu bar. Gemini's badge blends Google's four colors, as its current mark does.
- Settings names per-model weekly limits after the model Claude reports (e.g. "Fable Weekly") instead of a fixed "Opus Weekly".
- The popover's ••• menu is now a gear that opens Settings. Quit moved to General. The right-click menu, its account switchers and the status-page links are gone; accounts switch in each provider's tab.

### Removed
- Dead code left from the diagnostics report: unused redaction helpers, log accessors, `ProviderAuthPath.displayName`/`of`, onboarding notifications; stale comments about custom display mode and diagnostics. The old product philosophy doc (Claude + Codex only) is gone.
- The app appearance override (light/dark) and the 12/24-hour override; both follow the system.
- The previous update checker and About page (rebuilt, see Added), the Welcome/onboarding window, the Diagnostics tool, notifications, the debug-mode panel, and the Codex reset forecast (it polled the third-party codex-reset.com).
- Every language but English, and the localization tooling.
- Claude session-cookie sign-in (manual sessionKey entry and the embedded claude.ai login). Claude is OAuth-only; leftover cookie accounts are dropped on launch.
- The previous release scripts, CI, docs screenshots and the screenshot skill.

### Performance
- The menu bar no longer wakes every second: the popover's 1 Hz refresh timer (which kept running after the popover closed) is gone, and the popover observes the refresh manager directly instead of 14 bindings over mirrored copies.
- The refresh spinner no longer re-renders the whole popover at 60 fps; it is a `TimelineView` on the spinning view only.
- Polling pauses while the display sleeps or the session is switched out, and resumes with one refresh. Timers carry 10% tolerance.
- Icon redraws are coalesced to one per refresh; brand icons and date formatters are cached; log redaction regexes compile once; routine log lines are no longer fsynced; trace logging is compiled out of Release.
- Reset verification arms once per reset time and refreshes only the provider that reset. The redundant 10-minute Codex token timer is gone.

### Fixed
- Account list saves now run on a serial queue. Two quick saves (a token rotation plus another edit) could land out of order and persist an already-rotated refresh token.
- The menu bar icon cache now includes Antigravity's Claude/GPT percentages, which could show stale values.
- Claude-only menu bar icons were clipped at the medium and large sizes.
- "System" time format follows the Mac's 12/24-hour setting again.
- Leaked settings-window and launch-at-login observers; an unreleased URLSession per Codex token refresh.

### Changed
- **Renamed to UsageBar.** New bundle identifier `com.paulbokelman.UsageBar`, so UsageBar starts with fresh settings and Keychain entries. Ad-hoc signing by default. Sparkle automatic update checks are off until UsageBar has its own release feed. Removed the old website, appcast, release automation, donation links and translated READMEs.
