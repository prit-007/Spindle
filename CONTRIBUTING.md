# Contributing to Spindle

Spindle is a local-first Flutter music player monorepo. All contributions must
follow the project's non-negotiable gates in `AGENTS.md`.

---

## Before you contribute

Read these files in order:

1. **`AGENTS.md`** — standing rules, non-negotiable gates, and skills.
2. **`PLAN.md`** — architecture, corrected facts, roadmap, and task matrix.
3. **`FULL_APP_API_REPORT.md`** — exhaustive report of every package, screen,
   widget, function, and native module.
4. **`docs/adr/0001-ui-shell.md`** — the `forui` + bespoke painter UI decision.

---

## Development workflow

### 1. Create a feature branch

Branch names follow the pattern `improve/phase-<letter>-<slug>`:

```bash
git checkout -b improve/phase-c-gapless-mode
```

One branch per phase; one PR per task where practical.

### 2. Strict TDD

Write a failing test before any implementation. Never delete, skip, or weaken
an existing assertion to make a test pass.

```bash
# Dart packages
(cd packages/<package> && dart test)

# Flutter packages
(cd packages/<package> && flutter test)

# Rust
cargo test --manifest-path rust/Cargo.toml
```

### 3. Run the verification gate

The full gate must pass before any task is marked done:

```bash
./.agents/skills/tdd-guardrail-enforcer/scripts/verify_all.sh
```

This checks `core_domain` purity, `app_ui` isolation, Rust clippy + tests,
Drift codegen freshness, Dart/Flutter analyze across all packages, and all
test suites.

### 4. Golden tests (visual changes)

```bash
cd apps/player_app
flutter test --update-goldens   # inspect visual diff before committing
flutter test test/golden        # golden subset
```

### 5. Commit

Each commit contains tests + implementation + docs in one atomic commit.
Do not commit unless the gate passes.

```bash
git add -A
git commit -m "feat(phase-c): gapless mode toggle"
```

### 6. Open a PR

PR description must list:
- Task ID(s)
- Acceptance criteria
- What was verified on device (if playback-affecting)

---

## Monorepo layout

| Package | Purpose | Constraints |
|---------|---------|-------------|
| `core_domain` | Pure Dart entities, queue state machine, Troi pipeline, contracts | **ZERO** Flutter, Drift, FFI, or `dart:io` |
| `core_data` | Drift SQLite + FTS5, secure storage, parsers, Rust FFI bridge | Only package using `dart:ffi` |
| `audio_engine` | `mpv_audio_kit` wrapper, DSP graph, `audio_service`, MPRIS/SMTC | Dynamic-link `libmpv` (LGPL-3.0+) |
| `plugin_host` | Sandboxed plugin runner, manifest validator, Smart Replace | Allowlisted HTTP; no untrusted JS on UI isolate |
| `app_ui` | `forui` shell + bespoke `CustomPainter` media widgets | `forui` owns shell/chrome; no second UI library |
| `local_ai` | On-device AI trainer, mood scorer, playlist curator | All AI runs on-device; see `docs/local_ai_budget.md` |
| `player_app` | Flutter shell, bootstrap, platform media bridge | Composition root only |

---

## Licensing

`libmpv` is dynamically linked under LGPL-3.0+. In-app license notices are shown
in Settings → About → Licenses. Core builds remain free of proprietary blobs or
trackers (F-Droid compatible).

---

## Code of conduct

Be respectful, inclusive, and patient. Follow the project's existing code
style, naming conventions, and TDD discipline.

---

**Owner:** Prit V. Vasani · **Auth:** GitHub CLI (`gh`) credential helper
