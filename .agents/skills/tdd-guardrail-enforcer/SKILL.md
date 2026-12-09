---
name: tdd-guardrail-enforcer
description: Enforces strict Red-Green-Refactor Test-Driven Development, architectural boundary checks, and Dart/Rust static analysis gates across all features and bug fixes. Use whenever implementing new features, fixing bugs, or refactoring code in Dart, Flutter, or Rust, and before marking any task complete.
compatibility: Requires dart, flutter, cargo, and bash.
---

# TDD Guardrail & Verification Workflow

Follow this sequence for **every** code change. Do not skip steps.

## 1. Lock Interface & Edge Cases

Before writing implementation code, write down:

- The exact interface/function signature (Dart or Rust).
- Boundary conditions from `PLAN.md` §7, e.g. corrupt ID3 tags, zero-byte files,
  LRCLIB `±2 s` drift, network timeout mid-crossfade, Android process kill.
- Which package owns the change and which packages it must not import.

## 2. Red Phase — Failing Test First

- Write or update the test **before** touching `lib/` or `src/`.
- Test must fail on **behavior**, not syntax or missing import.
- Run the targeted command and confirm the failure reason:
  ```bash
  flutter test test/<file>_test.dart
  dart test test/<file>_test.dart
  cargo test --manifest-path rust/Cargo.toml <name>
  ```

## 3. Green Phase — Minimal Implementation

- Write only the production code required to satisfy the test.
- **Forbidden:** altering, skipping, or weakening an existing assertion unless the
  user explicitly approved a spec change. If a test seems wrong, stop and ask.

## 4. Refactor & Boundary Audit

- Remove duplication while all tests stay green.
- Confirm `packages/core_domain` has **zero** imports from:
  `package:flutter`, `package:drift`, `package:mpv_audio_kit`,
  `package:media_kit`, `dart:ffi`, `dart:io`.
- Confirm no untrusted parsing/JS/WASM/directory walk runs on the UI isolate.

## 5. Full Verification Gate

```bash
./.agents/skills/tdd-guardrail-enforcer/scripts/verify_all.sh
```

Fix every analyzer warning, clippy lint, and test failure before reporting done.
The script also enforces the `core_domain` purity rule.

## 6. Golden / Device Verification (when applicable)

- UI changes: `flutter test --update-goldens`, then inspect the visual diff.
- DSP/audio-service/Android changes: run the on-device checklist from the
  `libmpv-dsp-audio-service` skill (screen-off, BT reconnect, gapless, live EQ).

## 7. Report Format

When done, report:

1. Files added/changed.
2. Tests written and the command that proves them.
3. Verification command output summary.
4. Any remaining risk or deferred edge case.

## Guardrails

- Do not commit unless the user asks.
- Do not lower coverage, delete tests, or add `skip:` to get green.
- Do not mix unrelated refactors into a feature diff.
