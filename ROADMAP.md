# Roadmap

## Shipped

- **4.1.0**:
  - Universal binary (`arm64` + `x86_64`) and optional Developer ID signing & notarization pipeline (`work/notarize.sh`).
  - Modular Objective-C architecture (`GomEngine`, `GomPowerBackend`, `GomRules`, dedicated UI controllers) with isolated tests and strict static analysis.
  - Auto Layout popover and Settings window, visible `NSTableView` rule lists, and camera-notch fallback control window.
  - Automatic refresh of stale security-scoped bookmarks and safe orphan pruning in `gom-run`.
  - Multilingual documentation (`README.md`, `README.fr.md`, `README.ko.md`) and static site (`/`, `/fr/`, `/ko/`).
- **4.0 / 4.0.1**:
  - Open-app, Terminal (`gom-run`), and download automation rules with manual override priority.
  - Three languages (`en`, `fr`, `ko`), remaining-time ring, `+15 min` extension, Homebrew cask, and macOS CI.

## Under Consideration

- Enable Developer ID signing and Apple notarization on public releases once a distribution certificate is available.
- Time schedules, configurable battery threshold, and profiles.
- Testing on physical Intel Macs and older macOS versions (13 / 14).

Feature ideas and bug reports are welcome in [Issues](https://github.com/Pwapou/gom/issues). See [SECURITY.md](SECURITY.md) for confidential reports.
