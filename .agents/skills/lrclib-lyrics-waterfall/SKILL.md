---
name: lrclib-lyrics-waterfall
description: Guides lyrics fetching, LRC/ELRC parsing, word-level sync, caching, and rendering for the music player. Use when touching lyrics lookup order, title normalization, LRCLIB API calls, negative caching, sidecar .lrc files, embedded tags, or karaoke highlighting.
compatibility: Requires Flutter and network access for integration tests (mock in unit tests).
---

# Lyrics Waterfall (LRCLIB + local)

## Strict lookup order

1. **SQLite `lyrics_cache`** — serve instantly; respects negative TTL.
2. **Embedded tags** — `USLT`/`SYLT` ID3, Vorbis `LYRICS`.
3. **Sidecar files** — adjacent `.lrc` / `.elrc`.
4. **LRCLIB `/api/get`** — duration match within `±2 s`.
5. **LRCLIB `/api/v2/search`** — normalized title/artist scoring; parse
   `Lyricsfile` YAML when `hasWordSync: true`.

## Title normalization before network

Strip `(Remastered)`, `[Deluxe Edition]`, `feat. …`, trailing dash suffixes, and
extra whitespace. Match on artist + title + duration; never query with raw filename.

## Caching

- Cache hits by normalized `(title, artist, album, duration)`.
- Negative results store `not_found_at`; TTL 7 days. A miss must not hammer the
  API on every play.
- Word-sync data is cached separately from line-sync to avoid reparsing.

## Parsing

- LRC: `[mm:ss.xx]` lines; tolerate `[mm:ss]` and multiple timestamps per line.
- ELRC: enhanced word timestamps inside a line; keep line-level as fallback.
- `Lyricsfile` YAML: decode only when `hasWordSync` is true; validate shape and
  reject malformed input without throwing uncaught.
- Expose a manual offset slider; persist per-track offset.

## Procedure

1. Write failing tests with recorded fixtures (Red): cache-first, negative TTL,
   normalization, missing tags, malformed YAML.
2. Implement minimally (Green).
3. Verify no network call when cache is fresh.
4. Run `verify_all.sh`.

## Done checklist

- [ ] Order enforced: cache → tags → sidecar → get → search.
- [ ] `±2 s` duration rule on `/api/get`.
- [ ] 7-day negative cache.
- [ ] Word-sync rendering only when `hasWordSync: true`.
- [ ] Malformed input cannot crash the UI.
