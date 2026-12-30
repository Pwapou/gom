# Changelog

All notable changes to `gom` are documented here.

## [4.1.0] - 2026-12-29

### Added
- **Universal binary (`arm64` + `x86_64`)**: runs natively on both Apple Silicon and Intel Macs.
- **Camera notch support**: `NSStatusItem` remembers `⌘ + drag` placement (`autosaveName`), uses compact width when the menu bar clock is off, and automatically opens a standalone control window if hidden behind a notch (or whenever `gom.app` is reopened from Applications / Spotlight).
- **Visible rule lists**: replaced dropdown menus in **Settings → Automation** with scrollable `NSTableView` lists supporting Delete/Backspace removal and bundle ID tooltips.
- **Auto Layout UI**: rebuilt both the popover and Settings window with Auto Layout for clean adaptation across English, French, and Korean.
- **Optional Developer ID & notarization pipeline**: added `work/notarize.sh` and opt-in `GOM_SIGN_IDENTITY` / CI signing support.
- **Multilingual documentation & site**: English default `README.md` with `README.fr.md` and `README.ko.md`, static multilingual GitHub Pages (`/`, `/fr/`, `/ko/`), and `docs/og.png` social preview.

### Changed
- **Modular architecture**: split the monolithic `#include` implementation into focused Objective-C modules (`GomEngine`, `GomPowerBackend`, `GomRules`, `GomPanelView`, `GomSettingsWindowController`, `PowerSwitch`, `GomTests`).
- **DMG creation**: uses standard `hdiutil create` on macOS and CI, keeping `makehybrid` only as a sandbox fallback.
- **Default localization fallback**: changed `CFBundleDevelopmentRegion` from `fr` to `en`.
- **Homebrew cask**: updated `Casks/gom.rb` to `4.1.0` universal (`gom.zip`).

### Fixed
- Automatically refresh stale security-scoped bookmarks when macOS flags them during `restoreBookmarkForKey:`.
- Safely prune abandoned `job.*` and `monitor.*` directories older than 60 seconds on `gom-run` startup without following symlinks.
- Made power restriction handling consistent in `reconcile`: power blocks cancel active manual sessions (timed or unlimited) while leaving automatic rules unmuted to resume once power returns.
- Stopped polling `SMAppService` every 10 seconds while the Settings window is closed.
- Removed orphaned localization string (`"Liste des processus indisponible sur ce Mac."`).

## [4.0.1] - 2026-12-29

### Fixed
- Keep active toggle switches blue inside a non-key menu bar popover (`PowerSwitch`).
- Distribute `gom` and `gom-run` via Homebrew cask (`Casks/gom.rb`).

## [4.0] - 2026-12-29

### Added
- Local automation rules (open applications, Terminal tasks via `gom-run`, active downloads) with manual override priority.
- Remaining time ring, `+15 min` extension, global shortcut, login item toggle, and battery/AC safeguards.
- French, English, and Korean localization, macOS CI checks, and GitHub Pages site.

## [3.5] - 2026-12-29

### Added
- Initial public CC0 1.0 release of `gom` for macOS with App Sandbox, Hardened Runtime, and procedural CoreGraphics icon.
