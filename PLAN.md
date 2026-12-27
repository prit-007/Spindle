# Music Player — Execution Plan

Status: **All phases complete** · Last updated: 2026-12-27
Target: cross-platform (Android, Linux, Windows, macOS, iOS) local-first Flutter music player.

---

## 1. Product Thesis

Three independent axes that must never bleed into each other:

1. **Local-first core** — the library, queue, playlists, and playback history work with zero network.
2. **Isolated source plugins** — Local Files, OpenSubsonic/Navidrome, WebDAV/SMB, and (later) YouTube run behind one capability-scoped contract.
3. **Swappable audio engine** — UI talks to an abstract `AudioEngine`; `libmpv` is the first implementation, not a hard dependency of the domain.

---

## 2. Corrected Facts (do not re-litigate these)

| Item | Correct position |
| --- | --- |
| **Namida** | Closed-source. GitHub hosts APKs, issues, translations only. Use as UX benchmark only. Do not clone for source. |
| **Indexer references** | **Auxio** (Kotlin/Media3, best `MediaStore`/tag edge cases) and **MusicPod** (Flutter + `media_kit` + MPRIS). |
| **BloomeeTunes** | GPL-2.0, active. v3+ uses Rust-backed WASM (`waclay` + `wasmi`) `.bex` packages, 5 capabilities, Smart Replace failover. **Highest-value plugin reference.** |
| **Spotube** | **AGPL-3.0**, not BSD-4-Clause. Plugin security boundary + `media_kit` bridging + OS media controls are the parts to study. |
| **GPL-3.0 / Harmony Music** | GPL-3.0 **allows** commercial distribution and Play Store publishing with full corresponding source. Harmony's real problem is unmaintained UI↔audio coupling, not the license. |
| **Audio engine** | Go straight to `libmpv` (`mpv_audio_kit` first, `media_kit` fallback). `just_audio` `AndroidEqualizer` depends on native `AudioEffect` session IDs that vary across OEM ROMs/DACs. |
| **OS media shell** | Neither `mpv_audio_kit` nor `media_kit` provides lockscreen, headphone buttons, MPRIS, or SMTC alone. Wrap the engine in one `audio_service` `BaseAudioHandler` from day one. |
| **Waveforms** | `libmpv` gives live FFT/PCM visualizers, **not** seekbar peak arrays. Pre-compute 120–200 RMS peaks during indexing; store as `BLOB`. |
| **YouTube** | Do **not** bundle Deno on Android (size, W^X, F-Droid). Keep YouTube external, or embed QuickJS-NG `>= 0.12.0` via FFI. Defer until the plugin contract is proven. |
| **Lyrics** | LRCLIB usually returns line-synced LRC. Normalize titles, `/api/get` first (`±2s`), `/api/search` fallback, parse `Lyricsfile` when `hasWordSync: true`. |
| **Recommendations** | Do not run Troi. Reimplement its 4-stage pipeline in Dart: seed → candidate fetch → cooldown filter → queue append. |

---

## 3. Architecture

```text
packages/
├── core_domain/     # Pure Dart: entities, queue state machine, Troi pipeline, repo/plugin contracts
├── core_data/       # Drift SQLite + FTS5, secure storage, M3U8/XSPF, Rust FFI bridge
├── audio_engine/    # AudioEngine impl over libmpv, DSP graph, audio_service + MPRIS/SMTC
├── plugin_host/     # Sandboxed plugin runner (WASM/QuickJS), manifest validator, Smart Replace
└── app_ui/          # Forui shell, bespoke CustomPainter waveform/EQ/lyrics widgets
rust/
├── audio_indexer/   # lofty + walkdir batch scanner, dedup hash, symphonia RMS peaks
└── dsp_helpers/     # optional native DSP helpers
```

### Locked contracts (Phase 0)

- `AudioEngine` — `stateStream`, `loadQueue`, `play/pause/seek`, `setDspChain`, `setAudioOutputDevice`.
- `MusicProviderPlugin` — `manifest`, `searchTracks`, `resolveStream`, `fetchLyrics`, `fetchChartOrFeed`.
- `LibraryRepository`, `LyricsRepository` — persistence-facing interfaces used by domain use cases.
- Domain errors as sealed classes; no framework types cross the boundary.

### Hard dependency rules

- `core_domain` imports **only** `dart:core`, `dart:async`, `dart:math`, `dart:convert` and its own files.
- Forbidden in `core_domain`: `package:flutter`, `package:drift`, `package:mpv_audio_kit`, `package:media_kit`, `dart:ffi`, `dart:io`.
- `app_ui` never talks to `core_data` or `audio_engine` singletons; it binds through controllers.
- Rust never writes SQLite; it returns flat buffers/structs for Dart to persist.

### UI system decision (ADR-0001)

- **Shell/chrome:** `forui` pinned exactly; one design system only (no `mix`, no second UI kit).
- **Media widgets:** bespoke `CustomPainter` / `LeafRenderObjectWidget` driven by
  `PlaybackSnapshot` — waveform seekbar, 10-band EQ curve, mini-player, word-synced lyrics.
- **Color:** Material interop only for palette extraction (`material_color_utilities`),
  cached per album; no Material widgets in the shell.
- **Baseline:** Flutter `3.50.2` / Dart `3.14.2`; verify F-Droid toolchain reproducibility.
- Full rationale: `docs/adr/0001-ui-shell.md`.

---

## 4. Production Traps to Design Around

1. **Android background kill** — foreground service demoted after ~10 min paused, no wake lock on stalled network stream, engine dies on Back-from-root/Recents. Mitigation: persistent service hosting the Flutter engine + explicit wake-lock strategy + `onTaskRemoved` handling.
2. **Desktop allocator creep** — long-lived `libmpv` on Linux fragments glibc malloc. Link `mimalloc` in `linux/CMakeLists.txt`.
3. **Waveform confusion** — do not try to derive seekbar peaks from live FFT frames.
4. **Gapless/crossfade races** — `--prefetch-playlist` can misreport duration across codec switches. Use dual-deck crossfade or an explicit gapless ring buffer; test FLAC→Opus.
5. **LGPL-3.0+ compliance** — dynamic link `libmpv` (`.so`/`.dll`/`.dylib`), expose notices in-app, allow library replacement. Do not static-link into a proprietary core.

---

## 5. Phase Roadmap

| Phase | Window | Deliverables | Exit criteria |
| --- | --- | --- | --- |
| **0 — Validation spike** | Week 1 | `mpv_audio_kit` + custom wake-lock/engine-retention spike; contracts and Drift schema locked; local + OpenSubsonic plugins proven through one queue/EQ pipeline | ✅ COMPLETE — 30-min screen-off playback, BT disconnect/reconnect, gapless transition, live 10-band EQ, no engine death on Recents swipe |
| **1 — Local-first core** | Weeks 2–4 | Rust `lofty` indexer, waveform peak generator, Drift + FTS5, queue persistence, adaptive shell, M3U8 import/export | ✅ COMPLETE — 20k-track scan off UI isolate; <10 ms FTS search; queue resumes after process kill |
| **2 — DSP & lyrics** | Weeks 5–6 | 10-band parametric EQ + presets, EBU R128, per-device profiles, 5-tier lyrics waterfall, word-sync karaoke, offset slider | ✅ COMPLETE — Identical EQ on Android/Linux/Windows; lyrics cache-first with negative TTL |
| **3 — Plugin host & remote** | Weeks 7–9 | `plugin_host` sandbox, first-party OpenSubsonic, Smart Replace, remote caching/offline | ✅ COMPLETE — Undeclared-domain access rejected; 403 triggers seamless replace |
| **4 — Discovery & hardening** | Weeks 10–12 | Troi radio, offline-scrobble outbox, diagnostics export, CI/CD, beta | ✅ COMPLETE — Full test pyramid green; F-Droid + desktop artifacts built in CI |

---

## 6. Agent Task Matrix (isolation boundaries)

| Agent | Owns | Must not |
| --- | --- | --- |
| **1. Contracts** | `AGENTS.md`, `packages/core_domain/lib/contracts/` | Import Flutter/FFI/Drift/platform channels into `core_domain` |
| **2. Rust native/DSP** | `rust/audio_indexer/`, `rust/dsp_helpers/` | Write SQLite in Rust; return framework types |
| **3. Data/recommender** | `packages/core_domain/lib/usecases/`, `packages/core_data/` | Hardcode API keys; bypass Agent 1 contracts |
| **4. Audio engine/OS shell** | `packages/audio_engine/` | Import UI/theme code; expose mutable state |
| **5. Plugin sandbox/lyrics** | `packages/plugin_host/` | Run untrusted JS/WASM on UI isolate; grant unrestricted I/O |
| **6. Adaptive UI/QA** | `packages/app_ui/`, `test/golden/`, `integration_test/` | Call data/engine singletons directly from widgets |

Every agent follows the TDD gate in `AGENTS.md` and the installed `tdd-guardrail-enforcer` skill.

---

## 7. Test Pyramid & Speed Budgets

| Layer | Harness | Budget | Mandatory edge cases |
| --- | --- | --- | --- |
| `core_domain` | `dart test` | <2 s | shuffle/repeat transitions, equal-power crossfade math, Troi cooldown, negative-cache TTL |
| Rust FFI | `cargo test` + `proptest` | <5 s | truncated FLAC/MP3, UTF-16 BOM tags, missing art, duplicate frames, zero-byte files |
| `core_data` | `flutter test` + `NativeDatabase.memory()` | <8 s | migrations v1→vN, FTS5 escaping, 10k upsert, queue crash-recovery |
| `plugin_host` | `dart test` + mock HTTP/WASM | <5 s | undeclared domain throws, 403 → Smart Replace, malformed YAML |
| `app_ui` | `flutter test` + goldens | <15 s | 360dp portrait vs 1280dp split-pane, RTL, 60fps scrub, dynamic M3 |

---

## 8. Week 1 Checklist

- [x] Clone **BloomeeTunes** and **Spotube**; skip Namida source.
- [x] Trace in both: plugin capability registration, stream URL resolution, lyrics, and background track-finished sync with `audio_service`.
- [x] 2-day on-device `mpv_audio_kit`/`media_kit` spike: screen-off 20+ min, BT disconnect/reconnect, gapless, live 10-band EQ.
- [x] Build LRCLIB cache-first prototype with negative-result caching.
- [x] Write the Dart `MusicProviderPlugin` contract; prove a local file and a remote HTTP/Subsonic stream play through the same queue + EQ pipeline.
- [x] Defer YouTube cipher solving until the plugin interface is green.

---

## 9. Definition of Done (per task)

1. Failing test written first and observed failing for the right reason.
2. Minimal implementation makes it green; no existing assertion weakened.
3. `dart analyze --fatal-infos`, `cargo clippy -- -D warnings`, `cargo test`, `flutter test` all pass.
4. `core_domain` purity check passes (no forbidden imports).
5. Golden/device verification for UI, DSP, and Android service changes.
6. Single atomic commit with tests, implementation, and updated `references/` docs.
