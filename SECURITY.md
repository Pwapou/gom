# Security Policy

Please report security issues privately using [GitHub Security Advisories](https://github.com/Pwapou/gom/security/advisories/new). Do not include secrets, process lists, or personal files. Include your macOS version, `gom` version, and reproduction steps.

## Trust Boundaries

- **App Sandbox & Hardened Runtime**: `gom` is compiled with App Sandbox and Hardened Runtime. File access is restricted to user-selected read-only folders via security-scoped bookmarks (automatically refreshed when macOS flags them stale). No network access is requested.
- **Application rules**: Match bundle identifiers reported by macOS (`NSRunningApplication`). This is a convenience signal and does not verify publisher identity.
- **Optional `gom-run` helper**: Runs from your Terminal with your user privileges outside the sandbox and never runs as a background daemon. Watch mode checks exact executable names and your UID without reading command arguments. On startup, it prunes stale markers (> 60 s) owned by the current user without following symlinks. Command mode executes the command you supply—only run commands you trust.
- **Marker folder (`~/gom-jobs`)**: Any local process that can write into this directory could simulate activity. `gom` validates entries via `lstat` (no symlinks, matching UID), reads only modification timestamps, and never executes anything inside the folder. Disconnect it in Settings to revoke access.
- **Power impact**: Preventing sleep can increase battery drain. `gom` never disables screen locking or explicit manual sleep.

## Releases

Releases are published manually. The 4.1.0 artifacts use ad-hoc signatures without Apple notarization. SHA-256 checksums verify download integrity and do not replace a publisher signature.
