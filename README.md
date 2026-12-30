<img src="docs/icon.png" width="92" alt="Bear with a tangerine">

# gom

[![Release](https://img.shields.io/github/v/release/Pwapou/gom?label=release)](https://github.com/Pwapou/gom/releases/latest)
[![macOS 13+](https://img.shields.io/badge/macOS-13%2B%20Universal-39251b)](#installation--first-launch)
[![License: CC0-1.0](https://img.shields.io/badge/license-CC0%201.0-70584a)](LICENSE)

English · [Français](README.fr.md) · [한국어](README.ko.md)

**Keep your Mac awake just long enough.** `gom` lives in the menu bar and tells you *why* your Mac is staying awake — with zero external dependencies, strict App Sandbox, and ~1,000 lines of pure Objective-C. Interface in English, French, and Korean (follows macOS language).

[Website](https://pwapou.github.io/gom/) · [Releases](https://github.com/Pwapou/gom/releases) · [Changelog](CHANGELOG.md) · [Architecture](ARCHITECTURE.md) · [Security](SECURITY.md) · [Contributing](CONTRIBUTING.md)

![gom menu bar popover active because of Finder](docs/panel.png)

## Why gom?

| | gom | `caffeinate` | Full-featured keep-awake apps |
| --- | --- | --- | --- |
| **Footprint** | Pure Objective-C, no external deps, ~380 KB universal DMG | Built-in CLI | Often 15–50+ MB |
| **Sandbox & Privacy** | App Sandbox + Hardened Runtime, zero network, opt-in process signaling | CLI only | Often unsandboxed / scans all processes |
| **Transparency** | Shows the exact reason keeping your Mac awake | Terminal only | Varies |
| **Rules** | Open apps, Terminal jobs (`gom-run`), active downloads, timers, power limits | Flags only | Richer (schedules, triggers, profiles) |
| **License** | CC0 1.0 (Public Domain) | Proprietary | Proprietary / mixed |

## Installation & First Launch

Requires **macOS 13 (Ventura) or later** (**universal binary: Apple Silicon & Intel**). Unless signed with a Developer ID certificate, distributed binaries are ad-hoc signed without Apple notarization. If macOS blocks a downloaded copy, build it directly on your Mac. Do not disable Gatekeeper.

After downloading `gom.dmg` and `SHA256SUMS` from the same release, verify both files in their folder with `shasum -a 256 -c SHA256SUMS`. Quit any running copy, open the DMG, and drag `gom` to Applications. Launch `gom` from Applications.

On first launch, `gom` prevents automatic idle sleep indefinitely. Keeping the display awake is optional. **Option + click** toggles the state. **Right-click** always opens the popover. A timed session can be extended by 15 minutes (`+15 min`). The ring around the bear shows remaining time.

On MacBooks with a camera notch, moving the icon with **⌘ + drag** is remembered across restarts. If a crowded menu bar hides the icon behind the notch, `gom` automatically opens a compact control window — also reachable anytime by launching `gom` from Applications or Spotlight.

### Install with Homebrew

This repository also acts as a third-party tap. Review the [cask](Casks/gom.rb) before installing. If `gom` is already in Applications, avoid installing a second copy.

```sh
brew tap pwapou/gom https://github.com/Pwapou/gom.git
brew install --cask pwapou/gom/gom
```

The cask also installs `gom-run` in your `PATH`, so the shell alias below is not needed. Homebrew verifies the SHA-256 of `gom.zip`, which contains the same app as the DMG. To upgrade later, quit `gom` and run `brew upgrade --cask pwapou/gom/gom`.

### Build from Source

On any Mac with Apple Command Line Tools and Python 3, run from the repository root:

```sh
sh work/test.sh
sh work/build.sh
sh work/disk.sh
sh work/verify.sh
open outputs
```

By default, `build.sh` and `disk.sh` will not overwrite an existing bundle in `outputs/`; pass `GOM_OVERWRITE=1` to rebuild in place. If you have a Developer ID certificate, set `GOM_SIGN_IDENTITY` and run `sh work/notarize.sh` (see [ARCHITECTURE.md](ARCHITECTURE.md)). To measure idle CPU/RAM usage of a running instance, run `sh work/bench.sh`.

## Automation Rules

![Automation settings tab with a demo app and process rule](docs/settings.png)

In **Settings → Automation**, enable a category and add your rules. Active rules are shown in a list and can be removed with **Remove** or the Delete key. Each category can be toggled off without erasing its list. The examples above are not preconfigured.

- **Open applications** matches bundle identifiers of selected apps, even in the background. Closing all windows does not quit an app on macOS. Avoid adding Finder, which stays open.
- **Running processes** uses the optional `gom-run` helper described below. Executable names are case-sensitive.
- **Downloads** (in General) watches a user-selected read-only folder. `.crdownload`, `.part`, `.opdownload`, and `.download` entries modified within the last two minutes signal likely activity. Slow, stalled, or unrecognized transfers may not be detected.

The first matching rule replaces an unlimited manual session. Any single match is enough. Stopping manually or letting a timer finish pauses automatic detection until all matching activities end. Power restrictions take precedence: they cancel any active manual session, while automatic rules resume once power conditions are met again. Display sleep prevention always resets when a session ends.

### Using `gom-run` in the Terminal

`gom` stays strictly sandboxed and never enumerates system processes or reads command arguments. To signal only your own Terminal tasks, initialize the private local directory and add an alias in your shell session:

```sh
alias gom-run='/Applications/gom.app/Contents/Resources/gom-run'
gom-run --init
```

In **Settings → Automation**, click **Connect gom-jobs…**, choose `~/gom-jobs`, add `python3`, and enable **Running processes**. Then use either mode:

```sh
# Wrap a specific command
gom-run python3 my_script.py

# Or watch all instances of an executable name for your user until Ctrl+C
gom-run --watch python3
```

Watch mode matches the exact name reported by `pgrep`, which can differ from the command name, and must stay running. Very short tasks can finish between polls. Stale signals expire after 18 seconds on the next poll, and `gom-run` automatically prunes abandoned markers and directories older than 60 seconds on startup. Only temporary empty heartbeat files are stored — never command arguments. If you need sleep blocked from the very first second, start a manual timer.

## Project

[Architecture & Limits](ARCHITECTURE.md) · [Changelog](CHANGELOG.md) · [Roadmap](ROADMAP.md) · [Contributing](CONTRIBUTING.md) · [macOS CI](https://github.com/Pwapou/gom/actions) · [Issues](https://github.com/Pwapou/gom/issues)

Code, documentation, and artwork are dedicated to the public domain under [CC0 1.0 Universal](LICENSE).
