# Architecture of gom

`gom` is written in pure Objective-C with `AppKit`, `IOKit`, and `CoreGraphics`, with zero external dependencies and no Xcode project. `work/build.sh` compiles a universal binary (`arm64` + `x86_64`), renders icons procedurally with `CoreGraphics`, and signs the bundle with App Sandbox and Hardened Runtime (ad-hoc by default, or Developer ID + notarization via `GOM_SIGN_IDENTITY` and `work/notarize.sh`).

| Component | Responsibility |
| --- | --- |
| `work/gom.m` | Entry point, `NSStatusItem` (autosaved position & compact width), dynamic progress-ring icon, and fallback control window if hidden behind a camera notch |
| `work/GomEngine.h` / `.m` | Core state machine: sessions, timers, rule priority, read-only security-scoped bookmarks (with stale refresh), global shortcut, and usage stats |
| `work/GomPowerBackend.h` / `.m` | `IOKit` abstraction for system/display sleep assertions (`IOPMAssertionCreateWithDescription`) and power-source checks |
| `work/GomRules.h` / `.m` | Pure helpers: executable name validation, `lstat`/UID marker matching, download detection, and power restriction logic |
| `work/GomPanelView.h` / `.m` | Auto Layout menu bar popover, animated bear view, and quick controls |
| `work/GomSettingsWindowController.h` / `.m` | Auto Layout Settings window with visible `NSTableView` rule lists for open applications and running processes |
| `work/PowerSwitch.h` / `.m` | Custom blue switch retaining its active color inside a non-key popover |
| `work/GomTests.m` | Isolated unit & Auto Layout UI tests plus a live `IOKit` smoke test |
| `work/notarize.sh` | Optional `notarytool` submission and `stapler` stapling for Developer ID releases |
| `bin/gom-run` | Optional Terminal helper with automatic pruning of stale marker directories (> 60 s) |

## Priority Model

An inactive user session or a power restriction blocks keep-awake assertions. Power restrictions cancel any active manual session (timed or unlimited) without muting automatic rules, which resume once power conditions are met again. Otherwise, manual requests take precedence, followed by open applications, signaled processes, and active downloads. The popover displays a single cause. Open applications are re-evaluated on launch/termination notifications and every 10 seconds. Marker and download scans run asynchronously; stale results for an outdated configuration are discarded.

For finite sessions, `gom` schedules a local `NSTimer` and also sets a `powerd` timeout (`kIOPMAssertionTimeoutActionRelease`) so macOS releases the assertion even if the UI thread stalls. Quitting `gom` releases all assertions. All preferences and counters stay local. User-selected folders are stored as read-only security-scoped bookmarks, automatically refreshed if macOS marks them stale, and deleted when removed.

## Maintenance

Run local checks with `work/test.sh`, `work/build.sh`, `work/disk.sh`, and `work/verify.sh`. For Developer ID signing and notarization, set `GOM_SIGN_IDENTITY` and `notarytool` credentials (see `work/notarize.sh`). Run the tests with `GOM_REQUIRE_IOKIT=1` on macOS before publishing a release manually. Verify the published SHA-256 checksums of `gom.dmg` and `gom.zip` before updating `Casks/gom.rb`. Never commit private keys, Apple credentials, or user data directories.
