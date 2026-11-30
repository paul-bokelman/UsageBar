# Changelog

All notable changes to UsageBar are documented here. The format follows
[Keep a Changelog](https://keepachangelog.com/en/1.0.0/) and the project uses
[Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

### Added
- **Google Gemini provider.** Tracks the Gemini app's 5-hour and weekly compute limits (Google AI Plus / Pro / Ultra), the same numbers shown at gemini.google.com/usage. Sign-in happens inside UsageBar in an embedded Google sign-in window; a hidden, signed-in Gemini page then supplies usage by capturing and replaying the page's own GraphQL `getUsageInfo` request (its persisted-query signature changes with each Gemini web deploy, so it is never hard-coded). Removing the account clears UsageBar's Google cookies.
- Gemini gets its own warm palette (rose 5-hour ring, amber dashed weekly ring), a code-drawn sparkle brand mark, a popover column with plan badge, pace graph support, threshold and reset notifications, a session-expired notification, and a diagnostics runner.
- The popover and menu bar icon now support any number of providers (one column / icon group per configured provider) instead of exactly Claude + Codex.

### Changed
- **Project cut and renamed to UsageBar** (from Usage4Claude 3.5.0, MIT). New bundle identifier `com.paulbokelman.UsageBar`, so UsageBar installs alongside the original app and starts with fresh settings and Keychain entries. Ad-hoc signing by default. Sparkle automatic update checks are off until UsageBar has its own release feed. Removed the upstream website, appcast, release automation, donation links and translated READMEs.
