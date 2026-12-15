# Contributing to Spindle

Spindle is a local-first Flutter music player monorepo. All contributions must
follow the project's non-negotiable gates in [`AGENTS.md`](AGENTS.md).

---

## 1. Before you contribute

Read these files in order:

| File | What it covers |
|------|---------------|
| [`AGENTS.md`](AGENTS.md) | Standing rules, non-negotiable gates, skills |
| [`PLAN.md`](PLAN.md) | Architecture, corrected facts, roadmap, task matrix |
| [`FULL_APP_API_REPORT.md`](FULL_APP_API_REPORT.md) | Exhaustive report of every package, screen, widget, function, native module |
| [`docs/adr/0001-ui-shell.md`](docs/adr/0001-ui-shell.md) | `forui` + bespoke painter UI decision |

---

## 2. Development workflow

### Create a feature branch

Branch names follow the pattern `improve/phase-<letter>-<slug>`:

```bash
git checkout -b improve/phase-c-gapless-mode
```

One branch per phase; one PR per task where practical.

### Strict TDD

Write a **failing test first**, then implement the minimal change to make it
green. Never delete, skip, or weaken an existing assertion to make a test pass.

```bash
# Pure Dart packages
(cd packages/<package> && dart test)

# Flutter packages
(cd packages/<package> && flutter test)

# Rust
cargo test --manifest-path rust/Cargo.toml
```

### Format your code

```bash
(cd packages/<package> && dart format --output=none --set-exit-if-changed .)
```

### Analyze

```bash
(cd packages/<package> && dart analyze --fatal-infos)
# or for Flutter packages
(cd packages/<package> && flutter analyze --fatal-infos)
```

### Run the verification gate

The full gate **must pass** before any task is marked done:

```bash
./.agents/skills/tdd-guardrail-enforcer/scripts/verify_all.sh
```

This checks:
- `core_domain` purity (no forbidden imports)
- `app_ui` isolation (no persistence/engine singletons in widgets)
- `material_ui` allowlist (restricted to shell/routing files)
- Rust clippy + tests (`-D warnings`)
- Drift codegen freshness
- Dart/Flutter analyze across all packages (`--fatal-infos`)
- All package test suites
- Accessibility gate (K1–K5)

### Golden tests (visual changes)

```bash
cd apps/player_app
flutter test --update-goldens   # inspect visual diff before committing
flutter test test/golden        # golden subset
```

### Commit

Each commit contains **tests + implementation + docs** in one atomic commit.
Do not commit unless the gate passes.

```bash
git add -A
git commit -m "feat(phase-c): gapless mode toggle"
```

### Open a PR

PR description must list:
- Task ID(s)
- Acceptance criteria
- What was verified on device (if playback-affecting)

---

## 3. Monorepo layout

| Package | Purpose | Constraints |
|---------|---------|-------------|
| `core_domain` | Pure Dart entities, queue state machine, Troi pipeline, contracts | **ZERO** Flutter, Drift, FFI, or `dart:io` |
| `core_data` | Drift SQLite + FTS5, secure storage, parsers, Rust FFI bridge | Only package using `dart:ffi` |
| `audio_engine` | `mpv_audio_kit` wrapper, DSP graph, `audio_service`, MPRIS/SMTC | Dynamic-link `libmpv` (LGPL-3.0+) |
| `plugin_host` | Sandboxed plugin runner, manifest validator, Smart Replace | Allowlisted HTTP; no untrusted JS on UI isolate |
| `app_ui` | `forui` shell + bespoke `CustomPainter` media widgets | `forui` owns shell/chrome; no second UI library |
| `local_ai` | On-device AI trainer, mood scorer, playlist curator | All AI runs on-device; see `docs/local_ai_budget.md` |
| `player_app` | Flutter shell, bootstrap, platform media bridge | Composition root only |
| `rust/` | `audio_indexer` (lofty + walkdir + symphonia + tract-onnx) | C FFI via `serde_json` |

---

## 4. Code conventions

### Purity

`core_domain` must not import:
- `package:flutter`
- `package:drift`
- `package:mpv_audio_kit`
- `package:media_kit`
- `dart:ffi`
- `dart:io`

### One UI library

`forui` (pinned 0.28.1) owns shell and chrome. No `shadcn_*`, `mix`,
`fluent_ui`, `macos_ui`, or new component kits. Media widgets stay bespoke
`CustomPainter` or `LeafRenderObjectWidget`.

### Material

Material is used **only** for palette extraction (`material_color_utilities`),
executed off the UI isolate and cached per album. No Material widgets in the shell.

### Single source of truth

Widgets bind to controllers/`PlaybackSnapshot` streams. No new singletons or
direct `core_data` / `audio_engine` access from widget code.

### Logging

Use `AppLogger` with an appropriate `LogKind`. Never log track titles, file
paths, or tokens. `LogRedaction` must still pass.

### Copy

No jargon in user-facing strings. Use plain-language labels from
[`capability_labels.dart`](packages/app_ui/lib/src/plugins/capability_labels.dart).

---

## 5. Licensing

`libmpv` is dynamically linked under LGPL-3.0+. In-app license notices are shown
in Settings → About → Licenses. Core builds remain free of proprietary blobs or
trackers (F-Droid compatible).

---

## 6. Code of conduct

Be respectful, inclusive, and patient. Follow the project's existing code
style, naming conventions, and TDD discipline.

---

**Owner:** Prit V. Vasani · **Auth:** GitHub CLI (`gh`) credential helper
