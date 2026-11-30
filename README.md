# UsageBar

A macOS menu bar app that shows your AI subscription usage at a glance: **Claude**, **Codex (ChatGPT)** and **Google Gemini**.

Each provider gets its own rings in the menu bar and its own column in the popover, with the 5-hour and weekly windows, reset countdowns and pace graphs. English only.

## Providers

| Provider | What's tracked | Sign-in |
|---|---|---|
| Claude | 5-hour, weekly (all models + per-model), extra usage | OAuth in your browser |
| Codex | 5-hour, weekly, credits | OAuth in your browser |
| Gemini | Antigravity's Gemini-model 5-hour and weekly limits, plus its Claude/GPT limits | Your Antigravity sign-in (picked up automatically) |

Gemini usage comes from [Antigravity](https://antigravity.google)'s quota summary, the same numbers its quota panel shows. UsageBar reads the Google sign-in Antigravity keeps in the login keychain and refreshes it with Antigravity's own OAuth client, read from the installed app. Antigravity must be installed and signed in. This pool is separate from the Gemini app's limits at gemini.google.com/usage, so the numbers differ. The endpoint is undocumented and can break with an Antigravity update.

## Build

Requires Xcode 26 and macOS 26+.

```bash
swift test                                # unit tests for the pure model/parsing code
xcodebuild build -project UsageBar.xcodeproj -scheme UsageBar -configuration Debug
scripts/install.sh                        # Release build, installed to /Applications
```

The project signs with a local Apple Development identity so keychain "Always Allow" survives reinstalls. There is no updater; reinstall with `scripts/install.sh`.

## Origin and license

UsageBar began as a cut of [Usage4Claude](https://github.com/f-is-h/Usage4Claude) (MIT) on 2026-11-30 and is developed independently from that point. MIT licensed; see [LICENSE](LICENSE).
