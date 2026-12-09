---
name: foss-license-release-auditor
description: Guides license compliance, dependency auditing, CI/CD, and F-Droid/desktop release packaging for the music player. Use when adding dependencies, editing pubspec.lock or Cargo.lock, configuring GitHub Actions, preparing APK/AAB/AppImage/Flatpak/MSIX/DMG builds, or checking LGPL/GPL obligations and in-app notices.
compatibility: Requires bash, git, and platform build toolchains.
---

# FOSS License & Release Auditor

## When to use

- Adding/upgrading any dependency.
- CI workflow changes.
- F-Droid, Play Store, or desktop release work.
- Any `libmpv` / FFmpeg packaging change.

## License rules

- `libmpv` is **LGPL-3.0+**: dynamic-link it (`.so`/`.dll`/`.dylib`), keep it
  replaceable, and ship in-app license notices.
- Core builds must be free of proprietary blobs and trackers (F-Droid compatible).
- GPL-3.0 is acceptable for the app if full corresponding source is provided; it
  does not block monetization or Play Store.
- Reject copyleft-incompatible or advertising-clause (e.g. BSD-4-Clause) code
  unless the user explicitly accepts the friction.
- Spotube is AGPL-3.0 — do not copy its code into this repo; study patterns only.

## Audit procedure

1. Diff `pubspec.lock` and `Cargo.lock`; list new/changed licenses.
2. Flag anything not in the approved set (MIT, Apache-2.0, BSD-2/3, ISC,
   LGPL-2.1/3.0, GPL-3.0, CC0).
3. Verify `libmpv` remains dynamically linked and notices are present.
4. Confirm no analytics/tracker SDKs in the F-Droid flavor.
5. Confirm `About → Open Source Licenses` includes `libmpv`/FFmpeg attribution.

## CI/CD checklist

- [ ] Android: split-per-ABI APK + AAB.
- [ ] Linux: AppImage or Flatpak.
- [ ] Windows: MSIX.
- [ ] macOS: DMG.
- [ ] Reproducible where possible; pin toolchains.
- [ ] `verify_all.sh` runs as a required check.

## Done checklist

- [ ] No new incompatible license.
- [ ] LGPL dynamic-linking + notice confirmed.
- [ ] F-Droid flavor clean.
- [ ] Release artifacts build in CI.
- [ ] Changes recorded in `PLAN.md` or release notes.
