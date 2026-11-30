# Changelog

All notable changes to UsageBar are documented here. The format follows
[Keep a Changelog](https://keepachangelog.com/en/1.0.0/) and the project uses
[Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

### Added
- **Google Gemini provider, backed by Antigravity.** Reads `aicode.googleapis.com/v1alpha/remote:getUserQuotaSummary`, the quota Antigravity shows: Gemini models (5-hour and weekly) and Claude/GPT models (5-hour and weekly). UsageBar reuses the Google sign-in Antigravity stores in the login keychain (service `gemini`, account `antigravity`); since Antigravity rarely writes refreshed tokens back, UsageBar refreshes the access token itself with Antigravity's installed-app OAuth client, discovered at runtime from the installed Antigravity binary rather than shipped. Google doesn't rotate these refresh tokens, so Antigravity stays signed in. Gemini connects automatically on launch when Antigravity is signed in; removing the account stops that until it is connected again from Settings.
- Gemini gets its own warm palette (rose 5-hour ring, amber dashed weekly ring), a code-drawn sparkle brand mark, a popover column, pace graph support, threshold and reset notifications, a signed-out notification, and a diagnostics runner. Antigravity's Claude/GPT limits use a lime palette and appear in smart mode once they have been used, or in custom mode when selected.
- An earlier approach (embedded Google sign-in plus a hidden gemini.google.com/usage page) was dropped before release: Google's sign-in was unreliable in an embedded browser.
- The popover and menu bar icon now support any number of providers (one column / icon group per configured provider) instead of exactly Claude + Codex.

### Changed
- **Project cut and renamed to UsageBar** (from Usage4Claude 3.5.0, MIT). New bundle identifier `com.paulbokelman.UsageBar`, so UsageBar installs alongside the original app and starts with fresh settings and Keychain entries. Ad-hoc signing by default. Sparkle automatic update checks are off until UsageBar has its own release feed. Removed the upstream website, appcast, release automation, donation links and translated READMEs.
