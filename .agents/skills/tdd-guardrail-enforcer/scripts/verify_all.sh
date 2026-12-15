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

echo "==> app_ui material_ui allowlist check"
if [ -d packages/app_ui/lib ]; then
  bad_mat=$(grep -rn "package:material_ui" packages/app_ui/lib/ | grep -vE "app\.dart|library_view\.dart|playlist_view\.dart|home_view\.dart|settings_view\.dart" || true)
  if [ -n "$bad_mat" ]; then
    echo "ERROR: material_ui imported outside allowlisted routing/dialog files:"
    echo "$bad_mat"
    fail=1
  else
    echo "OK: material_ui restricted to allowlisted shell/routing files."
  fi
fi

echo "==> Rust clippy + tests"
if [ -f rust/Cargo.toml ]; then
  cargo clippy --manifest-path rust/Cargo.toml --all-targets -- -D warnings
  cargo test --manifest-path rust/Cargo.toml
  # Build cdylibs needed by Dart FFI tests
  cargo build --manifest-path rust/Cargo.toml -p mornye_js -p audio_indexer
else
  echo "SKIP: rust/Cargo.toml not created yet."
fi

echo "==> Accessibility gate (K1-K5)"
if [ -f packages/app_ui/test/phase_k_accessibility_test.dart ]; then
  (cd packages/app_ui && flutter test test/phase_k_accessibility_test.dart)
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
export MORNYE_JS_LIB="$ROOT/rust/target/debug/libmornye_js.so"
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
