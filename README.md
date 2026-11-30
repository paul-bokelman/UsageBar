# UsageBar

A macOS menu bar app that shows your AI subscription usage at a glance: **Claude**, **Codex (ChatGPT)** and **Google Gemini**.

Each provider gets its own rings in the menu bar and its own column in the popover, with the 5-hour and weekly windows, reset countdowns, pace graphs and threshold notifications.

## Providers

| Provider | What's tracked | Sign-in |
|---|---|---|
| Claude | 5-hour, weekly (all models + per-model), extra usage | OAuth in your browser |
| Codex | 5-hour, weekly, credits | OAuth in your browser |
| Gemini | Gemini app 5-hour and weekly compute limits (Google AI Plus / Pro / Ultra) | Google sign-in inside UsageBar |

Gemini usage is read from the same data that powers [gemini.google.com/usage](https://gemini.google.com/usage). It is an undocumented internal endpoint, so it can break when Google changes the web app.

## Build

Requires Xcode 26 and macOS 13+.

```bash
swift test                                # unit tests for the pure model/parsing code
xcodebuild build -project UsageBar.xcodeproj -scheme UsageBar -configuration Debug
python3 scripts/check_l10n.py             # localization key parity across 7 languages
```

The project builds with ad-hoc signing (`CODE_SIGN_IDENTITY = "-"`). `scripts/build.sh` produces a signed DMG and expects a local code-signing identity named `UsageBar-CodeSigning`.

## Updates

Sparkle is wired in but automatic update checks are off: there is no release feed yet. See the comment in `Config/Info.plist` before shipping updates.

## Origin and license

UsageBar began as a cut of [Usage4Claude](https://github.com/f-is-h/Usage4Claude) (MIT) on 2026-11-30 and is developed independently from that point. MIT licensed; see [LICENSE](LICENSE).
