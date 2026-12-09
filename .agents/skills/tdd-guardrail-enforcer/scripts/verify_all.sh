#!/usr/bin/env bash
# Full TDD + architecture gate. Skips stages whose project files do not exist yet,
# so it is usable from Phase 0 onward.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../../../.." && pwd)"
cd "$ROOT"

fail=0

echo "==> core_domain purity check"
if [ -d packages/core_domain/lib ]; then
  if grep -rnE "import ['\"](package:(flutter|drift|mpv_audio_kit|media_kit)|dart:(ffi|io))" packages/core_domain/lib/; then
    echo "ERROR: forbidden framework/FFI/io import in pure core_domain!"
    fail=1
  else
    echo "OK: no forbidden imports."
  fi
else
  echo "SKIP: packages/core_domain/lib not created yet."
fi

echo "==> app_ui isolation check"
if [ -d packages/app_ui/lib ]; then
  if grep -rnE "package:(drift|mpv_audio_kit|media_kit|audio_service)" packages/app_ui/lib/; then
    echo "ERROR: app_ui must not import persistence or audio-engine packages!"
    fail=1
  else
    echo "OK: app_ui is isolated from core_data/audio_engine."
  fi
else
  echo "SKIP: packages/app_ui/lib not created yet."
fi

echo "==> Rust clippy + tests"
if [ -f rust/Cargo.toml ]; then
  cargo clippy --manifest-path rust/Cargo.toml --all-targets -- -D warnings
  cargo test --manifest-path rust/Cargo.toml
else
  echo "SKIP: rust/Cargo.toml not created yet."
fi

echo "==> Drift codegen freshness"
if [ -f packages/core_data/pubspec.yaml ]; then
  (cd packages/core_data && dart run build_runner build)
else
  echo "SKIP: packages/core_data not created yet."
fi

echo "==> Dart/Flutter analyze"
analyzed=0
for pubspec in pubspec.yaml packages/*/pubspec.yaml apps/*/pubspec.yaml; do
  [ -f "$pubspec" ] || continue
  dir="$(dirname "$pubspec")"
  analyzed=1
  if grep -q "sdk: flutter" "$pubspec"; then
    (cd "$dir" && flutter analyze --fatal-infos)
  else
    (cd "$dir" && dart analyze --fatal-infos)
  fi
done
if [ "$analyzed" -eq 0 ]; then
  echo "SKIP: no pubspec.yaml yet."
fi

echo "==> Dart/Flutter tests"
tested=0
for pubspec in pubspec.yaml packages/*/pubspec.yaml apps/*/pubspec.yaml; do
  [ -f "$pubspec" ] || continue
  dir="$(dirname "$pubspec")"
  [ -d "$dir/test" ] || continue
  tested=1
  if grep -q "sdk: flutter" "$pubspec"; then
    (cd "$dir" && flutter test)
  else
    (cd "$dir" && dart test)
  fi
done
if [ "$tested" -eq 0 ]; then
  echo "SKIP: no test/ directory yet."
fi

if [ "$fail" -ne 0 ]; then
  echo "==> GATE FAILED"
  exit 1
fi

echo "==> All available TDD and architecture gates passed."
