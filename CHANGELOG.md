# Changelog

All notable changes to Spindle will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.0.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

### Added
- Root README.md, CONTRIBUTING.md, and docs/local_ai_budget.md documentation
- CI & Release pipeline (`.github/workflows/ci.yml`)
- Pull request and issue templates (`.github/`)
- Android Auto pure-Dart browse tree (6 categories, depth ≤ 3)
- Smart playlists with 7 rule types combined with AND
- Fix-tags review queue (non-destructive, library-record updates only)
- Duplicate review screen (hide-from-library, no file deletion)
- Home widget snapshot builder (no network calls)
- Per-album DSP profile resolver (album → device → global)
- Command palette: empty-query recents, `"> "` commands, `"@"` artist/album routing
- Listening stats CSV export (RFC-4180)
- Sleep timer quick action in Now Playing overflow and mini-player long-press menu
- Keystore-backed secure credential storage with file-to-keystore migration
- Storage budget enforcer (2 GB default, LRU eviction, never deletes library files)
- Trigram FTS5 index for Indic/CJK substring search
- Gzipped `.mplaybackup` with SHA-256 checksum and atomic import
- Duplicate detector with full-file SHA-256 confirmation

### Changed
- Reduced compact bottom navigation to 4 destinations (Home, Library, Search, Settings)
- Radio moved to Home section and Search "Stations" scope
- Plugins moved to Settings under "Sources" group
- About page created with libmpv LGPL-3.0+ notice, diagnostics, View logs
- Gapless is the default playback mode (crossfade opt-in, per D-1)
- Bit-perfect bypass shows disabled-state reason text
- Replay gain simplified to "Normal"/"Consistent loudness" with Advanced four-mode picker
- Smart Replace renamed to "Automatic fallback"
- Plugin capability labels shown in plain language (never raw identifiers)
- Default Home layout: Jump Back In, Quick Picks, Your Albums, Sonic Mixes
- For You view created for AI Picks and Auto-Suggested Online
- Shelf reason lines added under every shelf
- Mood pills separated from Show pills
- "Don't recommend" action with 4s Undo toast
- UndoController with 4s expiry for queue removal, playlist deletion, "Don't recommend"
- Confirmation dialogs for clean orphans, cache clears, backup overwrite
- ErrorCopy with 3-part user-facing copy per FailureCategory
- Offline banner and low-storage/cache-limit warnings
- 3-step first-run onboarding with permission denial path
- Grouped, searchable Settings with Privacy Dashboard
- Accessibility semantics on WaveformSeekbar, EqPanel, LyricsView
- Reduce-motion setting wired to MediaQuery.disableAnimations
- ARB localization files (en/hi/gu) with TODO(review) placeholders
- 48dp touch targets on primary interactive elements

### Fixed
- Removed 5-second periodic queue checkpoint (persists only on track change/pause/seek/background)
- C1: gapless mode produces zero volume-ramp calls on skipToNext
- C5: recovery toast (switchSource/refreshUrl, 4s auto-dismiss, deduped)
