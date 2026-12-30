# Contributing to gom

Contributions, bug reports, and translations are welcome. Before opening a pull request, please keep gom’s core constraints in mind:

- **Zero external dependencies**: pure Objective-C (`AppKit`, `IOKit`, `CoreGraphics`, standard macOS frameworks) compiled directly with `clang`.
- **Strict App Sandbox**: no network entitlement, read-only user-selected bookmarks only, no system-wide process enumeration.
- **Small and auditable**: prefer clear, focused modules over unnecessary abstractions.
- **Three languages**: every `T(@"...")` UI string must exist in `work/en.lproj`, `work/fr.lproj`, and `work/ko.lproj` with matching format specifiers.

## Local Development

From the repository root on macOS 13+ with Apple Command Line Tools and Python 3:

```sh
sh work/test.sh
GOM_OVERWRITE=1 sh work/build.sh
GOM_OVERWRITE=1 sh work/disk.sh
sh work/verify.sh
```

`work/test.sh` runs:
1. Unit and Auto Layout UI tests (`work/GomTests.m`), plus a live IOKit assertion smoke test (`GOM_REQUIRE_IOKIT=1` in CI).
2. `clang --analyze -Xanalyzer -analyzer-werror -Wall -Werror` across all Objective-C sources.
3. End-to-end `bin/gom-run` marker and stale-directory pruning checks.
4. `plutil -lint` and format-specifier parity checks across `en`, `fr`, and `ko`.

## Licensing

By contributing, you agree to dedicate your contributions to the public domain under [CC0 1.0 Universal](LICENSE). See [ARCHITECTURE.md](ARCHITECTURE.md) for component layout and [SECURITY.md](SECURITY.md) for security boundaries.
