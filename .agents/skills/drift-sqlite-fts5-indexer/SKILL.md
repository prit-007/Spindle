---
name: drift-sqlite-fts5-indexer
description: Guides database schema, migrations, library scanning, and search for the music player. Use when changing Drift tables, adding migrations, implementing incremental file scans, FTS5 search, queue persistence, lyrics cache, or scrobble outbox storage.
compatibility: Requires Flutter and Drift tooling.
---

# Drift + SQLite + FTS5 Indexer

## When to use

- Editing `packages/core_data` schema or DAOs.
- Adding/changing migrations.
- Incremental rescans, dedup, search, queue persistence, caches.

## Schema rules

- WAL mode on.
- Batched transactions, ~250 rows per commit.
- Store waveform peaks and other binary data as `BLOB`.
- Track files by `(path, mtime, byte_size)` for fast incremental rescans.
- Store duplicate keys as a partial-frame hash (first + middle 64 KB).
- Queue persistence: order, active index, position; write throttled ~5 s and on
  pause/background so process kills resume at the exact millisecond.
- `lyrics_cache` includes a `not_found_at` timestamp for negative TTL (7 days).

## Migrations

- Every schema change gets a migration + a migration test from the previous version.
- Never edit an already-released migration; add a new one.
- Test harness uses `NativeDatabase.memory()`.

## FTS5

- Define an external-content FTS5 table over title/artist/album/composer/lyrics.
- Escape user query input; do not interpolate raw FTS syntax (``*``, `"`, `-`, `:`).
- Target <10 ms search over 10k tracks; assert with a benchmark test if practical.

## Policy boundary

- `core_data` implements interfaces declared in `core_domain`.
- `core_domain` must never import Drift; map rows to pure domain entities at the
  repository boundary.
- Rust and plugins do not write the DB; Dart persists their results.

## Procedure

1. Write a failing migration/query test (Red).
2. Implement schema + DAO (Green).
3. Add a 10k-track upsert performance test.
4. Verify FTS special-character cases and queue crash-recovery.
5. Run `verify_all.sh`.

## Edge-case matrix

- [ ] Schema migrates v1→vN without data loss.
- [ ] FTS query with special characters does not throw.
- [ ] 10k-track batch upsert within budget.
- [ ] Queue restore after simulated process kill.
- [ ] Negative lyrics cache expires after TTL.
