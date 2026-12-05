<p align="center">
  <img src="Resources/AppIcon_1024.png" width="112" height="112" alt="Antigravity Monitor App Icon" />
</p>

<h1 align="center">Antigravity Monitor</h1>

<p align="center">
  A lightweight native macOS Menu Bar app for monitoring <strong>Google Antigravity</strong><br />
  <strong>5h / Weekly model quotas</strong> and <strong>Context Window usage</strong> in real time.
</p>

<p align="center">
  <strong>English</strong> · <a href="README.ko.md">한국어</a>
</p>

<p align="center">
  <img src="https://img.shields.io/badge/macOS-13.0%2B-000000?logo=apple&logoColor=white" alt="macOS 13+" />
  <img src="https://img.shields.io/badge/Swift-SwiftUI%20%2B%20AppKit-F05138?logo=swift&logoColor=white" alt="Swift" />
  <img src="https://img.shields.io/badge/Dependencies-Zero-34B24F" alt="Zero Dependencies" />
  <img src="https://img.shields.io/badge/License-MIT-blue" alt="MIT License" />
</p>

<p align="center">
  <img src="Resources/screenshot.png" width="380" alt="Antigravity Monitor Popover Screenshot" />
</p>

---

## Features

- **Dual Quota Menu Bar Display (`5h` / `wk`)**: Shows a dynamic circular ring gauge alongside `5h 93% / wk 56%` directly in your macOS menu bar. The ring automatically shifts from green (`>50%`) to amber (`20–50%`) to red (`<20%`) based on your most constrained quota.
- **Real-Time Context Window Monitor**: Lightweight 3-second polling of official Antigravity conversation transcripts (`transcript.jsonl`) across App, CLI, and IDE sessions—displaying **Instructions and tools / Conversation / Free** token breakdown, active model, and a recent-conversation switcher.
- **Side-by-Side Circular Quota Cards (`Usage`)**: Displays `Gemini Models` `5h limit` and `Weekly limit` side by side with large ring gauges and live second-by-second `Resets in ...` countdowns.
- **Collapsible Third-Party Model Group**: Keeps `Claude & GPT Models` cleanly collapsed by default with an inline summary, expanding smoothly on click.
- **Silent Windowless Auto-Sync**: Automatically launches the official `agy` CLI inside a hidden pseudo-terminal (PTY) on app launch, every 5 minutes, after macOS Antigravity App conversation updates (60s cooldown), and on manual refresh—fetching server quotas in ~4 seconds and exiting cleanly with **zero prompt token consumption** and no Terminal window popup.
- **Local Token Activity Summary**: Aggregates cumulative tokens and turn counts across all local sessions for the last 5 hours and 7 days.
- **Native macOS Experience**: Built with SwiftUI + AppKit, custom 24×24 Lucide vector icons, automatic Dark/Light Mode support, and one-click Launch at Login (`LaunchAgent`) toggle.

---

## Requirements

- **macOS 13.0 (Ventura) or later** (Apple Silicon / Intel)
- **Xcode Command Line Tools** (`swiftc`): install via `xcode-select --install` if needed
- **Google Antigravity** (App / CLI `agy` — [antigravity.google](https://antigravity.google))
  - For automatic server quota syncing, sign in once with `agy` in your terminal.

---

## Quick Install & Run

```bash
git clone https://github.com/jvisualschool/AntigravityMonitor.git
cd AntigravityMonitor

chmod +x Scripts/install.sh
./Scripts/install.sh
```

`Scripts/install.sh` automatically performs three steps:
1. Installs the official `statusLine` bridge script to `~/.gemini/antigravity-cli/statusline-bridge.sh` (mode `700`)
2. Safely merges the `statusLine` block into `~/.gemini/antigravity-cli/settings.json` (preserving existing settings, mode `0600`)
3. Compiles and ad-hoc signs `AntigravityMonitor.app`

Launch the app:
```bash
open ./AntigravityMonitor.app
```

> **Tip**: Move `AntigravityMonitor.app` into `/Applications` and click the **bolt (`zap`) icon** in the popover footer to enable **Launch at Login**.

---

## How It Works (100% Official Paths Only)

Antigravity Monitor never inspects private internal processes or undocumented RPC endpoints. It relies exclusively on two official Antigravity interfaces:

| Metric | Official Data Source | Refresh Cadence |
| --- | --- | --- |
| **Context Window & Local Activity** | `~/.gemini/antigravity*/brain/<id>/.system_generated/logs/transcript.jsonl` | Every 3s (with `mtime` + file-size caching) |
| **Usage (`5h` / `Weekly` Quotas)** | Official [CLI `statusLine`](https://antigravity.google/docs/cli/statusline) JSON bridge (`~/Library/Application Support/AntigravityMonitor/cli_status.json`) | On launch, every 5 min, after App chat updates (60s cooldown), or on manual refresh |

---

## Security & Privacy

- **100% Local Execution**: Sends zero telemetry or data to any third-party server.
- **No Unofficial Probing**: Does not scrape running process memory, inspect local ports, extract CSRF tokens, or call private internal RPCs.
- **Owner-Only File Permissions**: The bridge script uses `umask 077` and atomic `mktemp` writes so both the cache directory (`700`) and `cli_status.json` (`600`) are readable only by your macOS user account.
- **Minimal Permissions & Zero Dependencies**: Uses only Apple system frameworks (`SwiftUI`, `AppKit`, `Foundation`, `Darwin`)—no third-party packages and no AppleScript/Automation permission prompts.
- **No Secrets in Repository**: Account email, plan tier, and workspace paths are read locally at runtime only and are never stored in this repo.

---

## Project Structure

```text
.
├── Sources/
│   ├── AntigravityMonitorApp.swift   # @main SwiftUI MenuBarExtra & Retina ring renderer
│   ├── Models.swift                  # Context & quota models and formatters
│   ├── UsageStore.swift              # Live transcript watcher, cache parser, sync scheduler
│   ├── CLIQuotaSyncer.swift          # Windowless background PTY one-shot CLI syncer
│   ├── PopoverView.swift             # Context Window, side-by-side quota cards, activity UI
│   └── LucideIcon.swift              # 24x24 Lucide vector icon shapes
├── Resources/
│   ├── AppIcon.icns                  # macOS app icon bundle (16px–1024px)
│   ├── AppIcon_1024.png              # 1024x1024 squircle master icon
│   ├── logo_source.png               # Source logo asset
│   └── screenshot.png                # Popover screenshot (email redacted)
├── Scripts/
│   ├── install.sh                    # One-click bridge setup & app build script
│   ├── build_app.sh                  # Swift compiler & .app bundle packager
│   └── statusline-bridge.sh          # Official agy statusLine JSON bridge (0600 atomic write)
├── .gitignore
├── LICENSE
├── README.md                         # English documentation
└── README.ko.md                      # Korean documentation
```

---

## Uninstall

```bash
# 1. Quit the running app
pkill -x AntigravityMonitor 2>/dev/null || true

# 2. Remove LaunchAgent and local cache
rm -f ~/Library/LaunchAgents/com.antigravity.monitor.plist
rm -rf ~/Library/Application\ Support/AntigravityMonitor

# 3. Remove the CLI statusLine bridge (optionally remove the "statusLine" block from settings.json)
rm -f ~/.gemini/antigravity-cli/statusline-bridge.sh
```

---

## License

Released under the [MIT License](LICENSE).  
Google Antigravity name and logo belong to Google; this project is an unofficial open-source community utility.
