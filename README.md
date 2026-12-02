<p align="center">
  <img src="docs/images/app-icon.png" width="128" alt="UsageBar icon">
</p>

<h1 align="center">UsageBar</h1>

<p align="center">
  <b>Your Claude, Codex and Gemini limits, live in the menu bar.</b><br>
  See how much of every 5-hour and weekly window you've used, and when it resets.
</p>

<p align="center">
  <a href="https://github.com/paul-bokelman/UsageBar/releases/latest/download/UsageBar.dmg"><img src="https://img.shields.io/badge/Download_for_macOS-000000?style=for-the-badge&logo=apple&logoColor=white" alt="Download for macOS"></a>
</p>

<p align="center">
  <sub>Free and open source · macOS 26 or later · Signed and notarized by Apple</sub>
</p>

<br>

<p align="center">
  <img src="docs/images/hero.png" width="860" alt="UsageBar's popover showing Claude, Codex and Gemini usage under its menu bar icon">
</p>

<br>

## Every limit, one glance

Each provider gets a group of rings in the menu bar: the 5-hour window, the weekly window, and per-model weekly limits. They fill up and change color as you get closer to a limit.

Each provider has its own look: merge its 5-hour and weekly rings into one icon, hide the numbers, and use its brand colors, the classic palette, or your own.

<p align="center">
  <img src="docs/images/menubar-styles.png" width="760" alt="Menu bar styles: rings, logos with rings, and monochrome">
</p>

## Rings or pace

Click the icon for the details: every limit and when it resets. Show it as rings, or switch to the **pace graph**. It places each limit on its window's timeline against an even-burn line: above the line, you're spending faster than the window refills.

<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/images/popover-pace-dark.png">
    <img src="docs/images/popover-pace-light.png" width="760" alt="Pace graph view of the popover">
  </picture>
</p>

## Providers

| | Tracks | Sign-in |
|---|---|---|
| **Claude** | 5-hour, weekly, per-model weekly, extra usage | Your Claude account, in the browser |
| **Codex** | 5-hour, weekly, credits | Your ChatGPT account, in the browser |
| **Gemini** | Gemini 5-hour and weekly, plus Antigravity's Claude/GPT limits | Picked up from [Antigravity](https://antigravity.google) |

Use any one of them, or all three side by side.

## Install

1. [Download UsageBar.dmg](https://github.com/paul-bokelman/UsageBar/releases/latest/download/UsageBar.dmg) and drag **UsageBar** into Applications.
2. Open it and sign in to Claude or Codex from Settings. If Antigravity is signed in, Gemini connects on its own.

UsageBar keeps itself up to date. New versions also land on [Releases](https://github.com/paul-bokelman/UsageBar/releases).

## Private by design

UsageBar talks only to Anthropic, OpenAI and Google, using the same usage endpoints their own apps use, and to GitHub to check for updates. Sign-in tokens live in your macOS Keychain. No analytics, no telemetry, no server of ours.

<details>
<summary><b>Notes on Gemini</b></summary>
<br>

Gemini usage comes from Antigravity's quota summary, the same numbers its quota panel shows. UsageBar reuses the Google sign-in Antigravity keeps in your login keychain and refreshes it with the OAuth client of your installed copy of Antigravity, so Antigravity must be installed and signed in. This pool is separate from the Gemini app's limits at gemini.google.com, so the numbers differ. The endpoint is undocumented and may break with an Antigravity update.
</details>

<details>
<summary><b>Build from source</b></summary>
<br>

Requires Xcode 26 and macOS 26.

```bash
git clone https://github.com/paul-bokelman/UsageBar.git && cd UsageBar
swift test                          # unit tests for the pure model and parsing code
open UsageBar.xcodeproj             # pick your own signing team, then build and run
```

The [contributing guide](CONTRIBUTING.md) covers the rest, from demo mode to how releases are cut.
</details>

## Contributing

Bug reports, provider requests and pull requests are welcome. Read the [contributing guide](CONTRIBUTING.md) first, and report security problems [privately](.github/SECURITY.md).

<br>

<sub>UsageBar started as a fork of <a href="https://github.com/f-is-h/Usage4Claude">Usage4Claude</a> by f-is-h. MIT licensed, see <a href="LICENSE">LICENSE</a>.</sub>
