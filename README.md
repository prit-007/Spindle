# Spindle — Local-First Flutter Music Player

**Status:** Phase 0 validation complete · Phases A–N improvement pass complete
**License:** LGPL-3.0+ (dynamically linked libmpv) · F-Droid compatible
**Flutter:** 3.50.2 · **Dart:** 3.14.2

Spindle is a local-first, cross-platform music player built as a Flutter monorepo.
It keeps your library, queue, playlists, and playback history fully offline, runs
source plugins behind a capability-scoped sandbox, and plays audio through a
swappable `libmpv` engine wrapped by `audio_service` for OS media controls.

---

## Table of Contents

- [Product thesis](#product-thesis)
- [Monorepo layout](#monorepo-layout)
- [Architecture decisions](#architecture-decisions)
- [Getting started](#getting-started)
- [Verification gates](#verification-gates)
- [Phase roadmap](#phase-roadmap)
- [Documentation](#documentation)
- [Licensing](#licensing)

---

## Product thesis

Three independent axes that must never bleed into each other:

1. **Local-first core** — the library, queue, playlists, and playback history
   work with zero network. Everything scans, indexes, and plays from local files
   first.
2. **Isolated source plugins** — Local Files, OpenSubsonic/Navidrome, WebDAV, and
   (later) YouTube run behind one capability-scoped contract. Plugins are
   sandboxed with an allowlisted HTTP client and per-call timeout budgets.
3. **Swappable audio engine** — UI talks to an abstract `AudioEngine`;
   `libmpv` (via `mpv_audio_kit`) is the first implementation, not a hard
   dependency of the domain layer.

---

## Monorepo layout

```
packages/
├── core_domain/     # Pure Dart: entities, queue state machine, Troi radio,
│                     repository/plugin interfaces. ZERO Flutter/Drift/FFI/dart:io.
├── core_data/       # Drift SQLite + FTS5, secure storage, M3U8/XSPF parsers,
│                     Rust FFI bridge.
├── audio_engine/    # AudioEngine impl over libmpv, DSP graph, audio_service
│                     + MPRIS/SMTC.
├── plugin_host/     # Sandboxed plugin runner (WASM/QuickJS), manifest validator,
│                     Smart Replace failover, LRCLIB client.
├── app_ui/          # forui shell, bespoke CustomPainter waveform/EQ/lyrics widgets.
└── local_ai/        # On-device AI trainer, mood scorer, playlist curator.
apps/
└── player_app/      # Flutter shell, bootstrap composition root, platform bridge.
rust/
└── audio_indexer/   # lofty + walkdir batch scanner, dedup hash, symphonia RMS peaks.
```

---

## Architecture decisions

Key decisions are recorded in `docs/decisions.md` and `docs/adr/`:

| ADR | Title | Summary |
|-----|-------|---------|
| 0001 | UI Shell — Forui + Bespoke Media Widgets | `forui` 0.28.1 owns shell/chrome; media widgets are bespoke `CustomPainter` painters; Material only for palette extraction |

**Hard dependency rules:**

- `core_domain` imports only `dart:core`, `dart:async`, `dart:math`, `dart:convert` and its own files.
- Forbidden in `core_domain`: `package:flutter`, `package:drift`, `package:mpv_audio_kit`, `package:media_kit`, `dart:ffi`, `dart:io`.
- `app_ui` never talks to `core_data` or `audio_engine` singletons; it binds through controllers.
- Rust never writes SQLite; it returns flat buffers/structs for Dart to persist.
- Dynamic-link `libmpv` (LGPL-3.0+); ship in-app license notices; F-Droid compatible.

---

## Getting started

### Prerequisites

- Flutter 3.50.2+
- Dart 3.14.2+
- Android SDK (for Android builds)
- Rust toolchain (for the native audio indexer)

### Install dependencies

The monorepo has no single root `pubspec.yaml`; each package manages its own:

```bash
# Dart packages
cd packages/core_domain && dart pub get
cd packages/core_data && dart pub get
cd packages/audio_engine && flutter pub get
cd packages/plugin_host && dart pub get
cd packages/app_ui && flutter pub get
cd packages/local_ai && dart pub get

# Flutter app
cd apps/player_app && flutter pub get
```

### Build the Rust indexer

```bash
cd rust
cargo build --release
```

### Run

```bash
cd apps/player_app
flutter run
```

---

## Verification gates

Run the full TDD + architecture gate before any commit or release:

```bash
./.agents/skills/tdd-guardrail-enforcer/scripts/verify_all.sh
```

This checks:
- `core_domain` purity (no forbidden imports)
- `app_ui` isolation (no persistence/engine singletons in widgets)
- Rust clippy + tests (`-D warnings`)
- Drift codegen freshness
- Dart/Flutter analyze across all packages (`--fatal-infos`)
- All package test suites

Per-package commands:

```bash
(cd packages/core_domain && dart analyze --fatal-infos && dart test)
(cd packages/core_data && flutter analyze --fatal-infos && flutter test)
(cd packages/audio_engine && flutter analyze --fatal-infos && flutter test)
(cd packages/plugin_host && dart analyze --fatal-infos && dart test)
(cd packages/app_ui && flutter analyze --fatal-infos && flutter test)
(cd packages/local_ai && dart analyze --fatal-infos && dart test)
cargo clippy --manifest-path rust/Cargo.toml --all-targets -- -D warnings
cargo test --manifest-path rust/Cargo.toml
```

Golden tests (visual regression):

```bash
cd apps/player_app
flutter test --update-goldens   # inspect visual diff before committing
flutter test test/golden        # golden subset
```

---

## Phase roadmap

| Phase | Focus |
|-------|-------|
| **0 — Validation spike** | `mpv_audio_kit` + dual-deck gapless engine, Drift schema, contracts |
| **A — Information architecture** | 4-tab mobile nav, desktop sidebar, About page, per-tab state |
| **B — Surface ownership** | Single canonical owner per surface per form factor |
| **C — Playback correctness** | Gapless/crossfade modes, bit-perfect honesty, replay gain, scrobble visibility, recovery toast |
| **D — Plugin trust** | Plain-language capability labels, plugin domains before install, Smart Replace rename, plain-language health |
| **E — Home redesign** | 4 default sections, For You view, shelf reason lines, mood/show pill split, "Don't recommend" |
| **F — Library** | Filter chips, empty states, layout editor in Settings, non-Latin sort keys, keyboard-safe seek |
| **G — Now Playing** | Fixed transport, signal path tab, romanized/translated lyrics, contrast, Sync button, motion gating |
| **H — Feedback/errors** | UndoController, confirmation policy, error copy, offline/low-storage indicators |
| **I — First run** | 3-step onboarding, permission denial path, empty-library guidance |
| **J — Settings IA** | Grouped + searchable settings, privacy dashboard |
| **K — Accessibility/l10n** | Semantics, 48dp touch targets, 200% scaling, reduce motion, ARB files (en/hi/gu) |
| **L — Data/storage/security** | Trigram FTS5, duplicate full-hash detection, gzip backup, Keystore credentials, storage budget |
| **M — New features** | Smart playlists, fix-tags review, duplicate review, Android Auto, home widget, per-album DSP, palette improvements, CSV export, sleep timer UI |
| **N — Quality gates** | Golden matrix, frame budget, crash-recovery test, accessibility gate, device validation log |

---

## Documentation

| Doc | Path | Description |
|-----|------|-------------|
| Architecture decision records | `docs/adr/` | UI shell decision (0001) |
| Agent log | `docs/agent_log.md` | Per-phase change log with test counts |
| Owner decisions | `docs/decisions.md` | Recorded owner decisions (D-1 to D-8) |
| UI surface ownership | `docs/ui_surfaces.md` | Canonical owners per surface per form factor |
| Error copy | `docs/error_copy.md` | 3-part user-facing error copy per `FailureCategory` |
| Keyboard shortcuts | `docs/keyboard.md` | Global and widget-scoped key bindings |
| Android Auto | `docs/android_auto.md` | Requirements and browse tree design |
| Device validation | `docs/device_validation_log.md` | Redmi 9 validation results |
| Hardware verification | `docs/hardware_verification.md` | Kill-switch and SMTC checks |
| Full App & API Report | `FULL_APP_API_REPORT.md` | Exhaustive 14-section report of all code |
| Execution plan | `PLAN.md` | Architecture, roadmap, and task matrix |
| Standing rules | `AGENTS.md` | Non-negotiable gates and skills |

---

## Licensing

`libmpv` is dynamically linked and distributed under **LGPL-3.0+**. The app ships
in-app license notices (Settings → About → Licenses) and keeps core builds free of
proprietary blobs or trackers, remaining F-Droid compatible.

See `docs/error_copy.md` for the plain-language error copy standard, and
`AGENTS.md` for the project's non-negotiable gates.

---

## Contributing

1. Create a feature branch: `improve/phase-<letter>-<slug>`
2. Write a failing test first (Strict TDD)
3. Implement the minimal change to make it green
4. Run `./.agents/skills/tdd-guardrail-enforcer/scripts/verify_all.sh`
5. Commit tests + implementation + docs in one atomic commit
6. Open a PR with task ID, acceptance criteria, and device verification

---

**Owner:** Prit V. Vasani · **Auth:** GitHub CLI (`gh`) credential helper
