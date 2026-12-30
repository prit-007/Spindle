# Releasing Spindle

Checklist for cutting a reproducible Spindle release across Dart/Flutter packages and Rust crates.

## 1. Version Bump

1. Update `version:` in `apps/player_app/pubspec.yaml` and package `pubspec.yaml` files (`major.minor.patch+build`).
2. Update `currentAppVersion` default / passed version in `apps/player_app/lib/bootstrap.dart`.
3. Update `version = "..."` in `rust/audio_indexer/Cargo.toml` and `rust/mornye_js/Cargo.toml` if native crates changed.
4. Update `CHANGELOG.md` and `README.md`.

## 2. Verification Gate

Before tagging:

```bash
dart format apps/ packages/
./.agents/skills/tdd-guardrail-enforcer/scripts/verify_all.sh
```

## 3. Tag & Checksums

Push the release tag on the merged `main` commit (`vX.Y.Z`). CI builds:
- Android split-per-ABI APKs + AAB
- Linux AppImage / tarball, Windows ZIP / installer, macOS DMG
- SHA-256 checksums (`sha256sum` / GitHub artifact digest) published in the GitHub Release body so `GitHubReleasesUpdateRepository` can verify every download before installation.

## 4. F-Droid Reproducibility

F-Droid builds pass `--dart-define=FDROID=true`, which sets `kIsFdroidBuild = true` at compile time, removing all self-update network requests and installer intents.
