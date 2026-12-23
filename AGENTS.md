# AGENTS.md — Standing Rules

Project: local-first Flutter music player. Pure-Dart domain, isolated source plugins, swappable `libmpv` audio engine.

Read `PLAN.md` for architecture, corrected research facts, roadmap, and the agent task matrix.

---

## Monorepo Layout

- `packages/core_domain` — pure Dart entities, queue state machine, Troi radio pipeline, repository/plugin interfaces. **ZERO** Flutter, Drift, FFI, or `dart:io` imports.
- `packages/core_data` — Drift SQLite + FTS5, secure storage, M3U8/XSPF parsers, Rust FFI bridge.
- `packages/audio_engine` — `mpv_audio_kit` wrapper, FFmpeg DSP graph, `audio_service`, MPRIS/SMTC.
- `packages/plugin_host` — sandboxed plugin runner, manifest validator, Smart Replace failover, LRCLIB client.
- `packages/app_ui` — `forui` shell/chrome + bespoke `CustomPainter` media widgets (waveform seekbar, EQ curve, mini-player, synced lyrics). See `docs/adr/0001-ui-shell.md`.
- `rust/` — `audio_indexer` (`lofty` + `walkdir` + `symphonia`) via `flutter_rust_bridge`.

---

## Non-Negotiable Gates

1. **Strict TDD** — write the failing test before implementation. Never delete, skip, or weaken an existing assertion to pass a build unless the user explicitly approved a spec change.
2. **Verification before completion** — run:
   ```bash
   ./.agents/skills/tdd-guardrail-enforcer/scripts/verify_all.sh
   ```
   Resolve every analyzer warning, clippy lint, and test failure before reporting done.
3. **Background safety** — never run directory walks, tag parsing, plugin JS, or WASM on the Flutter UI isolate. Stream batches from isolates/FFI.
4. **Purity** — `core_domain` must not import `package:flutter`, `package:drift`, `package:mpv_audio_kit`, `package:media_kit`, `dart:ffi`, or `dart:io`.
5. **Licensing** — dynamic-link `libmpv` (LGPL-3.0+), ship in-app notices, and keep core builds free of proprietary blobs/trackers (F-Droid compatible).
6. **Atomic commits** — tests + implementation + doc updates in one commit, only after formatting (`dart format --output=none --set-exit-if-changed .` across all Dart/Flutter packages) and all gates pass. Do not commit unless the user asks.
7. **One UI system** — `forui` owns shell/chrome; media controls are bespoke painters. Do not add a second component library (`mix`, `shadcn_*`, `fluent_ui`, `macos_ui`). Pin exact versions.
8. **Single source of truth for state** — widgets bind to controllers/`PlaybackSnapshot` streams; no data/engine singletons in widget code.

---

## Skills — load when the task matches

| Skill | Load when |
| --- | --- |
| `tdd-guardrail-enforcer` | Any feature, bug fix, or refactor (always) |
| `flutter-rust-ffi-bridge` | Editing `rust/`, FFI bindings, native decoding |
| `libmpv-dsp-audio-service` | Playback, FFmpeg filters, EQ, crossfade, background service |
| `drift-sqlite-fts5-indexer` | Schema, migrations, scanning, search |
| `wasm-plugin-sandbox` | Plugin host, manifests, Smart Replace |
| `lrclib-lyrics-waterfall` | Lyrics fetch, LRC/ELRC parsing, cache |
| `foss-license-release-auditor` | New deps, CI, F-Droid/desktop releases |

Skills live in `.agents/skills/<name>/SKILL.md` (Agent Skills spec). Each has a `name` + `description`; load the full body only when the trigger matches.

---

## Commands

```bash
# Per-package (monorepo has no single root pubspec)
(cd packages/core_domain && dart format --output=none --set-exit-if-changed . && dart analyze --fatal-infos && dart test)
(cd packages/app_ui && dart format --output=none --set-exit-if-changed . && flutter analyze --fatal-infos && flutter test)
flutter test --update-goldens           # inspect visual diff before committing
flutter test test/golden                # golden subset

# Rust
cargo clippy --manifest-path rust/Cargo.toml --all-targets -- -D warnings
cargo test --manifest-path rust/Cargo.toml

# Device validation (Phase 0)
adb shell dumpsys media_session         # verify foreground service + session state
```

---

## Phase 0 Truths (do not re-derive)

- Namida is closed-source — UX benchmark only.
- Spotube is AGPL-3.0; study its plugin security boundary, not its license.
- GPL-3.0 permits monetization/Play Store with full source — not a blocker.
- `libmpv` is the engine; `audio_service` is the OS shell from day one.
- Seekbar waveforms are pre-computed RMS peaks in SQLite, not live FFT.
- Do not bundle Deno for YouTube; defer cipher solving.
- UI baseline is Flutter 3.50.2 / Dart 3.14.2; `forui` is pinned exact until 1.0.
