## Summary

<!-- Briefly describe what this PR changes and why. -->

## Verification checklist

- [ ] `sh work/test.sh` passes (engine/UI tests, `clang --analyze`, `gom-run` tests, localization parity)
- [ ] `GOM_OVERWRITE=1 sh work/build.sh && GOM_OVERWRITE=1 sh work/disk.sh && sh work/verify.sh` succeeds
- [ ] Zero external dependencies added
- [ ] App Sandbox entitlements in `work/gom.entitlements` remain minimal (no network access)
- [ ] Any new user-facing strings are localized in `en.lproj`, `fr.lproj`, and `ko.lproj`
