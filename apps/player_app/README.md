# Spindle Shell (`apps/player_app`)

Platform entrypoint, dependency bootstrap, native bridges, and release packaging for **Spindle**.

## Bootstrap Responsibilities (`lib/bootstrap.dart`)

- Initializes Drift SQLite (`AppDatabase`), Rust FFI (`audio_indexer`, `mornye_js`), `libmpv` (`MpvAudioEngine`), and `audio_service` / MPRIS / SMTC (`PlatformMediaBridge`).
- Hydrates persisted queue, playback DSP, personal archive metadata, AI trainer weights, and library folders off the UI isolate (`_initializeBackground`).
- Wires `AudioPreloadCache` (Wi-Fi-gated background preloading of the next 2 remote tracks + zero-redownload promotion in `onDownloadTrack`).
- Wires `GitHubReleasesUpdateRepository` + `MainActivity` / desktop installer hooks when `FDROID=false`.

## Distribution Modes (`standard` vs. `fdroid`)

| Mode | Dart Define | Self-Updater & `REQUEST_INSTALL_PACKAGES` |
| --- | --- | --- |
| **Standard (GitHub Releases)** | *(default)* `--dart-define=FDROID=false` | Enabled (`GitHubReleasesUpdateRepository`, `UpdatesSettingsPage`, SHA-256 verified APK/desktop download) |
| **F-Droid (Reproducible)** | `--dart-define=FDROID=true` | Disabled at compile time (`kIsFdroidBuild == true`; zero update network calls or installer intents) |

## Android Build & Signing

```bash
# Standard split-per-ABI APKs
flutter build apk --split-per-abi

# F-Droid reproducible build (updater disabled)
flutter build apk --split-per-abi --dart-define=FDROID=true
```

Release signing uses environment variables or `android/key.properties` in CI; debug builds fall back to the standard Android debug keystore.

## Desktop Packaging

- **Linux**: `flutter build linux --release` (packaged as AppImage / tarball with bundled `libmpv` + Rust `.so`).
- **Windows**: `flutter build windows --release` (packaged as ZIP / installer with `libmpv-2.dll` + Rust `.dll`).
- **macOS**: `flutter build macos --release` (packaged as `.dmg`).
