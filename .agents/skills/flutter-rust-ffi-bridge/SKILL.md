---
name: flutter-rust-ffi-bridge
description: Guides edits to Rust crates, flutter_rust_bridge bindings, and native decoding for the music player. Use when adding or changing Rust APIs, batch metadata scanning, waveform peak extraction, dedup hashing, FFI structs/buffers, or cross-compiling for Android/Linux/Windows/macOS.
compatibility: Requires cargo, flutter_rust_bridge_codegen, and Flutter toolchains for target platforms.
---

# Flutter ⇄ Rust FFI Bridge

## When to use

- Editing `rust/audio_indexer/` or `rust/dsp_helpers/`.
- Regenerating `flutter_rust_bridge` bindings.
- Adding metadata, dedup, or waveform extraction that must leave the UI isolate.

## Ownership boundary

- Rust **scans and decodes**; Dart **persists**. Never write SQLite from Rust.
- Return flat, owned structs (`Vec<TrackMeta>`, `Uint8List` peaks) that cross FFI
  cheaply. Avoid returning trait objects or nested framework types.
- One API = one responsibility. Keep FFI surface small and versioned.

## Procedure

1. **Define the Rust API** with explicit input/output structs and a doc comment.
   Use `#[frb]` annotations as required by the generated bridge.
2. **Write Rust tests first** in `#[cfg(test)]` modules (Red), covering:
   truncated FLAC/MP3 headers, UTF-16 BOM tags, missing cover art, zero-byte
   files, duplicate audio frames under different names.
3. **Implement minimally** (Green), then `cargo clippy -- -D warnings` + `cargo test`.
4. **Regenerate bindings**:
   ```bash
   flutter_rust_bridge_codegen generate
   ```
5. **Write Dart integration test** that feeds a fixture and asserts the mapped
   domain object. Run `flutter test`.
6. **Cross-compile sanity** for the current phase target:
   ```bash
   cargo build --manifest-path rust/Cargo.toml --target aarch64-linux-android --release
   cargo build --manifest-path rust/Cargo.toml --target x86_64-unknown-linux-gnu --release
   cargo build --manifest-path rust/Cargo.toml --target x86_64-pc-windows-msvc --release
   ```

## Safety rules

- No `unwrap`/`expect` on untrusted file bytes; return typed errors.
- Catch panics at the FFI boundary so a bad file cannot abort the app.
- Never hold a Rust lock across an await or a callback into Dart.
- Stream scan results in batches (≈250 tracks / ≈200 peak samples) rather than
  materializing a whole 20k-track library in memory.
- Do not log raw file paths or tags at info level (privacy).

## Batch scanner contract

- Incremental key: `(path, mtime, byte_size)`.
- Duplicate detector: hash of first + middle 64 KB audio frames.
- Waveform: 120–200 RMS peaks normalized to `0..255`, stored as SQLite `BLOB`.

## Done checklist

- [ ] Rust tests + clippy pass.
- [ ] Bindings regenerated and committed together with Dart usage.
- [ ] Dart integration test passes.
- [ ] No SQLite access in Rust.
- [ ] `verify_all.sh` passes.
