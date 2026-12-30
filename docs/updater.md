# In-App Updater (`core_domain` + `core_data` + `app_ui`)

Spindle includes an optional, SHA-256 verified GitHub Releases updater modeled on Metrolist's update flow.

## Architecture

- **`core_domain`**: `AppReleaseInfo`, `isNewerSemver(current, latest)`, and `AppUpdateRepository` interface (zero `dart:io` or `http`).
- **`core_data`**: `GitHubReleasesUpdateRepository` queries `https://api.github.com/repos/prit-007/Spindle/releases/latest` (or `/releases` when Nightly/Prereleases is enabled).
- **`app_ui`**: `PlayerController` throttles automatic startup checks to once every **12 hours**, tracks `lastNotifiedReleaseTag`, and surfaces a dismissible banner in `AdaptiveShell` plus `UpdatesSettingsPage` in Settings.
- **`apps/player_app`**: Downloads the matched asset (`arm64-v8a` / `armeabi-v7a` / `x86_64` APK, `.AppImage`, `.exe`/`.zip`, or `.dmg`), verifies its SHA-256 digest against the release checksum, and triggers Android `FileProvider` + `ACTION_INSTALL_PACKAGE` (with the `spindle_updates` notification channel) or opens the verified desktop installer.

## F-Droid Exclusion

Building with `--dart-define=FDROID=true` sets `kIsFdroidBuild = true`, disabling all update network checks, downloaders, and installer prompts at compile time.
