# Changelog

All notable changes to UsageBar are documented here. The format follows
[Keep a Changelog](https://keepachangelog.com/en/1.0.0/) and the project uses
[Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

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
