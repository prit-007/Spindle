# Spindle — Local-First Music Player

Play your music, your way — offline, private, and fully under your control.

Spindle is a cross-platform music player that keeps your library, playlists, and
playback history entirely on your device. No accounts, no cloud, no tracking.
Just your music, wherever you are.

---

## For Users

### What Spindle does

- **Local-first playback** — Scan your music folders and play FLAC, MP3, WAV,
  and more directly from your device. Everything works offline.
- **Gapless & crossfade** — Seamless transitions between tracks, with true
  gapless mode for live albums and concept albums.
- **10-band EQ & DSP** — Shape your sound with a parametric equalizer,
  loudness normalization, limiter, and playback speed controls.
- **Lyrical Music Video Stage & Personal Archive** — Full-bleed `NowPlayingView`
  poster stage with Impeller `ambient_mesh.frag` BPM-synced GPU shader breathing,
  spinning jewel-case disc, editorial typography (`Playfair Display`,
  `Cormorant Garamond`, `Montserrat`), per-track liner notes, golden lyric highlights,
  1-tap lyric poster cards, and `Save Frame PNG` export (persisted in Drift SQLite and `.mplaybackup`).
- **Lyrics** — Synced lyrics with word-level draw-phase highlighting, fetched from
  embedded tags, sidecar files, or LRCLIB (with your consent).
- **Sources & plugins** — Connect YouTube Music (`/youtubei/v1/next` `RDAMVM` radio +
  `mornye_js` cipher runtime), OpenSubsonic/Navidrome, WebDAV/Nextcloud,
  Internet Archive, Audius, Radio Browser, SomaFM, and Mornye `.mplug` plugins
  through a secure plugin sandbox.
- **Full-metadata offline downloads & Wi-Fi preload** — Pre-cache the next 2 remote
  tracks on Wi-Fi and promote cached audio + `.lrc` directly into the Drift library
  without re-downloading.
- **Fast-learning hybrid AI recommendations** — On-device 1-interaction `LocalAiTrainer`
  (entity EWMA posteriors + session momentum + 16D LinUCB + 30-day decay) and
  `AiWorkerIsolate` power auto-queue, "Albums For You", and YTM-blended radio mixes.
- **Live radio frequencies** — Tune internet radio stations with live `ICY`
  metadata, 1-tap track lookup, and offline saving.
- **Smart playlists** — Rule-based playlists that update automatically as your
  library changes.
- **Sleep timer** — Stop playback after a set time or at the end of the track.
- **Cross-platform** — Android, Linux, Windows, macOS, and iOS.

### Get it

| Distribution | Channel | In-App Updater | Notes |
| --- | --- | --- | --- |
| **Standard** | [GitHub Releases](https://github.com/prit-007/Spindle/releases) | Enabled (`UpdatesSettingsPage`) | SHA-256 verified APK & desktop installers |
| **F-Droid** | F-Droid (`--dart-define=FDROID=true`) | Disabled at compile time | Reproducible, zero self-update network calls |
| **Source** | [Building](#building) below | Configurable | Supports Linux, Windows, macOS, Android |

### Supported platforms

| Platform | Status |
|----------|--------|
| Android | APK + App Bundle |
| Linux | Desktop build |
| Windows | Desktop build |
| macOS | Desktop build |
| iOS | Coming soon |

---

## For Contributors

Spindle is a Flutter monorepo. If you want to hack on it, read
[CONTRIBUTING.md](CONTRIBUTING.md) for the full development workflow, TDD
requirements, and project structure.

---

## Monorepo layout

```
packages/
├── core_domain/     # Pure Dart entities, queue state machine, Troi radio,
│                     repository/plugin interfaces. No Flutter/Drift/FFI/dart:io.
├── core_data/       # Drift SQLite + FTS5, secure storage, M3U8/XSPF parsers,
│                     Rust FFI bridge.
├── audio_engine/    # libmpv playback engine, DSP graph, audio_service,
│                     MPRIS/SMTC.
├── plugin_host/     # Sandboxed plugin runner, manifest validator,
│                     Smart Replace failover, LRCLIB client.
├── app_ui/          # forui shell, bespoke CustomPainter media widgets.
└── local_ai/        # On-device AI trainer, mood scorer, playlist curator.
apps/
└── player_app/      # Flutter shell, bootstrap, platform media bridge.
rust/
├── audio_indexer/   # lofty + walkdir batch scanner, symphonia RMS peaks & 16D DSP.
└── mornye_js/       # QuickJS-NG sandboxed JS runtime for YT cipher & .mplug plugins.
```

---

## Architecture decisions

Key decisions are recorded in [`docs/adr/0001-ui-shell.md`](docs/adr/0001-ui-shell.md):

- **`forui`** owns the shell/chrome (pinned at 0.28.1)
- Media widgets are bespoke `CustomPainter` painters
- Material is used **only** for palette extraction — no Material widgets in the shell
- `libmpv` is dynamically linked (LGPL-3.0+) for F-Droid compatibility

Hard dependency rules:

- `core_domain` imports only `dart:core`, `dart:async`, `dart:math`,
  `dart:convert` — no Flutter, Drift, FFI, or `dart:io`
- `app_ui` never talks to `core_data` or `audio_engine` singletons
- Rust never writes SQLite; it returns data for Dart to persist

---

## Building

### Prerequisites

- Flutter 3.50.2+
- Dart 3.14.2+
- Android SDK (for Android builds)
- Rust toolchain (for the native audio indexer)

### Install dependencies

The monorepo has no single root `pubspec.yaml` — each package manages its own:

```bash
# Pure Dart packages
cd packages/core_domain && dart pub get
cd packages/core_data && dart pub get
cd packages/plugin_host && dart pub get
cd packages/local_ai && dart pub get

# Flutter packages
cd packages/audio_engine && flutter pub get
cd packages/app_ui && flutter pub get
cd apps/player_app && flutter pub get
```

### Build the Rust audio indexer

```bash
cd rust
cargo build --release
```

### Run the app

```bash
cd apps/player_app
flutter run
```

---

## Verification

Run the full TDD + architecture gate before any commit:

```bash
./.agents/skills/tdd-guardrail-enforcer/scripts/verify_all.sh
```

This checks `core_domain` purity, `app_ui` isolation, Rust clippy + tests,
Drift codegen freshness, Dart/Flutter analyze, and all package test suites.

---

## Licensing

`libmpv` is dynamically linked and distributed under **LGPL-3.0+**. The app
ships in-app license notices (Settings → About → Licenses) and keeps core builds
free of proprietary blobs or trackers, remaining F-Droid compatible.

See [`docs/error_copy.md`](docs/error_copy.md) for the plain-language error copy
standard, and [`AGENTS.md`](AGENTS.md) for the project's non-negotiable gates.
