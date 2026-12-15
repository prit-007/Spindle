# Music Player — Complete App & API Report

Generated: Sun Dec 13 2026

This is the exhaustive profiling report covering every page, function, widget,
service, data model, native module, plugin, and design-system element in the
local-first Flutter music player monorepo.

---

## Table of Contents

1. [Product Thesis & System Motto](#1-product-thesis--system-motto)
2. [Monorepo Layout & Module Boundaries](#2-monorepo-layout--module-boundaries)
3. [Design System (ADR-0001)](#3-design-system-adr-0001)
4. [Phase Roadmap](#4-phase-roadmap)
5. [core_domain — Pure Dart Domain Layer](#5-core_domain---pure-dart-domain-layer)
   - 5.1 Entities & Models
   - 5.2 Contracts / Interfaces
   - 5.3 Queue State Machine
   - 5.4 Troi Radio (4-Stage Pipeline)
   - 5.5 Error Model & Recovery Policy
   - 5.6 Services (EQ, Cue, Metadata, CRDT)
6. [core_data — Data / Persistence Layer](#6-core_data---data--persistence-layer)
   - 6.1 Drift Schema (All Tables)
   - 6.2 Repository Implementations
   - 6.3 Rust FFI Bridge (indexer + thumbnails)
   - 6.4 Codecs, Caches, Backups
7. [audio_engine — Playback & OS Shell](#7-audio_engine---playback--os-shell)
   - 7.1 AudioEngine Contract
   - 7.2 Dual-Deck Gapless Engine
   - 7.3 MpvPlayer Interface & MpvKitPlayer
   - 7.4 DSP Chain & Effects
   - 7.5 audio_service / MPRIS / SMTC Bridge
   - 7.6 Lyrics Waterfall (5-Tier) & LRCLIB
   - 7.7 iTunes Artwork Client
8. [plugin_host — Sandboxed Plugin System](#8-plugin_host---sandboxed-plugin-system)
   - 8.1 PluginHost & Security
   - 8.2 Allowlisted HTTP Client
   - 8.3 Built-in Plugins (Local, OpenSubsonic, Jellyfin, WebDAV, Internet Archive, Radio Browser, Audius, YT Music)
   - 8.4 Mornye JS/WASM Runtime & FFI Engine
   - 8.5 Plugin Health & Smart Replace
9. [app_ui — UI Shell & Media Widgets](#9-app_ui---ui-shell--media-widgets)
   - 9.1 App Bootstrap & Composition Root
   - 9.2 Adaptive Shell
   - 9.3 PlayerController (State Hub)
   - 9.4 Screens (Home, Library, Search, Now Playing, Radio, Plugins, Settings, Logs, etc.)
   - 9.5 Widgets (Waveform Seekbar, MiniPlayer, EQ Panel, LyricsView, etc.)
   - 9.6 Theme & Palette
   - 9.7 Logging & Diagnostics
10. [local_ai — On-Device AI Personalization](#10-local_ai---on-device-ai-personalization)
11. [rust/ — Native Audio Indexer](#11-rust---native-audio-indexer)
12. [apps/player_app — Flutter Shell](#12-appsplayer_app---flutter-shell)
13. [Verification & Gates](#13-verification--gates)
14. [Device Validation Protocol](#14-device-validation-protocol)

---

## 1. Product Thesis & System Motto

### Motto

> "Local-first core, isolated source plugins, swappable libmpv audio engine."

### Three Independent Axes (never bleed into each other)

| Axis | Description |
|------|-------------|
| **Local-first core** | Library, queue, playlists, playback history all work with zero network. |
| **Isolated source plugins** | Local Files, OpenSubsonic/Navidrome, WebDAV/SMB, Radio Browser, Audius, Internet Archive, YouTube Music (via Piped) run behind one capability-scoped contract. |
| **Swappable audio engine** | UI talks to abstract `AudioEngine`; `libmpv` (`mpv_audio_kit`) is the first implementation, not a hard domain dependency. |

### Non-Negotiable Gates

1. Strict TDD — failing test written first; never weaken an existing assertion.
2. Full gate `verify_all.sh` must pass before release.
3. `core_domain` purity — ZERO Flutter/Drift/FFI/`dart:io` imports.
4. No second UI library — `forui` owns shell/chrome; media widgets are bespoke `CustomPainter`.
5. Atomic commits — tests + implementation + docs in one commit.
6. Dynamic-link `libmpv` (LGPL-3.0+); ship in-app notices; F-Droid compatible.
7. Single source of truth — widgets bind to controllers/`PlaybackSnapshot` streams; no data/engine singletons in widget code.

---

## 2. Monorepo Layout & Module Boundaries

```
packages/
├── core_domain/     # Pure Dart: entities, queue state machine, Troi pipeline,
│                    # repo/plugin interfaces. ZERO Flutter/Drift/FFI/dart:io.
├── core_data/       # Drift SQLite + FTS5, secure storage, M3U8/XSPF parsers,
│                    # Rust FFI bridge.
├── audio_engine/    # mpv_audio_kit wrapper, FFmpeg DSP graph, audio_service,
│                    # MPRIS/SMTC, lyrics waterfall.
├── plugin_host/     # Sandboxed plugin runner, manifest validator, Smart Replace,
│                    # LRCLIB client, Mornye JS/WASM runtime.
├── app_ui/          # forui shell/chrome + bespoke CustomPainter media widgets
│                    # (waveform seekbar, EQ curve, mini-player, synced lyrics).
└── local_ai/        # On-device AI trainer, mood scorer, playlist curator.
rust/
├── audio_indexer/   # lofty + walkdir batch scanner, dedup hash, symphonia RMS peaks,
│                    # YAMNet-style 16D acoustic features, C FFI via serde_json.
└── dsp_helpers/     # optional native DSP helpers
apps/
└── player_app/      # Flutter shell: bootstrap, platform media bridge, native
                     # Android/iOS/Linux/Windows/macOS project folders.
```

### Hard Dependency Rules

- `core_domain` imports only `dart:core`, `dart:async`, `dart:math`, `dart:convert` and its own files.
- Forbidden in `core_domain`: `package:flutter`, `package:drift`, `package:mpv_audio_kit`, `package:media_kit`, `dart:ffi`, `dart:io`.
- `app_ui` never talks to `core_data` or `audio_engine` singletons; binds through controllers.
- Rust never writes SQLite; returns flat buffers/structs for Dart to persist.
- UI baseline: Flutter 3.50.2 / Dart 3.14.2; `forui` pinned exact (0.28.1).

---

## 3. Design System (ADR-0001)

### Decision: `forui` as single shell/chrome design system

Evaluated candidates on 2026-12-07:

| Package | Latest | Requires Flutter | Notes |
|---------|--------|-----------------|-------|
| `forui` | 0.28.1 | >=3.50.0 | Minimal shadcn-style; `FResizable`, context menus, desktop+touch |
| `shadcn_ui` | 0.61.2 | >=3.47.0 | Strong token system; large 0.x surface |
| `shadcn_flutter` | 0.0.55 | >=3.47.0 | No Material dependency; loses `Scaffold`/`Icons.*` |
| `una` | 0.1.2 | >=3.50.0 | Published 2026-12-04; heavy transitive deps |
| `mix` | 2.5.0 | >=3.44.0 | Styling framework, not a component kit |

### Rules

1. Use **`forui`** as the single shell/chrome design system, pinned exactly.
2. Build media widgets **bespoke**: waveform seekbar, 10-band EQ curve, mini-player, word-synced lyrics via `CustomPainter` / `LeafRenderObjectWidget`, driven by `PlaybackSnapshot` and wrapped in `RepaintBoundary`.
3. Use Material **only** for album-art palette extraction (`material_color_utilities`), off the UI isolate, cached per album. No Material widgets in the shell.
4. Do not add a second component/styling system (`mix`, `shadcn_*`, `fluent_ui`, `macos_ui`).
5. Use Impeller fragment shaders (`.frag`) for animated album-art backgrounds instead of unmaintained `mesh_gradient`.

### Consequences

- Desktop layout gets real resizable split panes and denser chrome without fighting Material defaults.
- We own accessibility, focus traversal, keyboard shortcuts, RTL, text scaling, 200% scaling, and semantics for bespoke media widgets. Golden + semantics tests are mandatory.
- `forui` is pre-1.0: pin exact, review changelogs, keep shell usage behind `packages/app_ui` wrappers.
- Material interop for palette extraction adds `material_color_utilities` only, not a second widget system.

### Theme Presets

| Preset | Label | Accent | Background |
|--------|-------|--------|------------|
| `metrolist` | Metrolist Dark | `#38BDF8` (sky) | `#090A0D` |
| `walkmanRetro` | Walkman Retro | `#F59E0B` (Hi-Res gold/amber) | `#0B0B0D` |

---

## 4. Phase Roadmap

| Phase | Window | Deliverables | Exit Criteria |
|-------|--------|--------------|---------------|
| **0 — Validation spike** | Week 1 | `mpv_audio_kit` + custom wake-lock/engine-retention spike; contracts and Drift schema locked; local + OpenSubsonic plugins proven through one queue/EQ pipeline | 30-min screen-off playback, BT disconnect/reconnect, gapless transition, live 10-band EQ, no engine death on Recents swipe |
| **1 — Local-first core** | Weeks 2–4 | Rust `lofty` indexer, waveform peak generator, Drift + FTS5, queue persistence, adaptive shell, M3U8 import/export | 20k-track scan off UI isolate; <10 ms FTS search; queue resumes after process kill |
| **2 — DSP & lyrics** | Weeks 5–6 | 10-band parametric EQ + presets, EBU R128, per-device profiles, 5-tier lyrics waterfall, word-sync karaoke, offset slider | Identical EQ on Android/Linux/Windows; lyrics cache-first with negative TTL |
| **3 — Plugin host & remote** | Weeks 7–9 | `plugin_host` sandbox, first-party OpenSubsonic, Smart Replace, remote caching/offline | Undeclared-domain access rejected; 403 triggers seamless replace |
| **4 — Discovery & hardening** | Weeks 10–12 | Troi radio, offline-scrobble outbox, diagnostics export, CI/CD, beta | Full test pyramid green; F-Droid + desktop artifacts built in CI |

---

## 5. core_domain — Pure Dart Domain Layer

`packages/core_domain/lib/core_domain.dart` is the barrel export. It re-exports:
- All contracts (audio_engine, embedding_repository, library_repository, music_provider_plugin, play_history_repository, playlist_repository, queue_repository)
- Errors (domain_exception, playback_recovery_policy)
- Models (lyrics, lyrics_provider, backup_metadata, cache_stats, layout_config, listening_stats, playlist, playback, playback_audio_math, playback_progress, plugin, queue, sleep_timer, track)
- Queue (playback_coordinator, queue_controller)
- Radio (radio_recommender)
- Search (semantic_search)
- Services (auto_eq_parser, cue_sheet_parser, metadata_cleaner, multi_artist_parser)
- Sync (crdt_sync)

### 5.1 Entities & Models

#### Track (`models/track.dart`)

A playable media item independent of its source. Fields:

| Field | Type | Description |
|-------|------|-------------|
| `id` | String | Stable id within `sourceId` |
| `title` | String | Track title |
| `artist` | String | Track artist |
| `album` | String? | Album name |
| `composer` | String? | Composer |
| `genre` | String? | Genre |
| `year` | int? | Release year |
| `trackNumber` | int? | Track number within album/disc |
| `discNumber` | int? | Disc number within release |
| `bitrate` | int? | Audio bitrate in kbps |
| `sampleRate` | int? | Sample rate in Hz |
| `format` | String? | Container/codec (flac, mp3, opus) |
| `isrc` | String? | International Standard Recording Code |
| `duration` | Duration | Total duration (default `Duration.zero`) |
| `sourceId` | String | Source plugin id (`local`, `opensubsonic`, etc.) |
| `uri` | Uri? | Local file or remote stream location |
| `streamHeaders` | Map<String,String> | Optional HTTP headers for remote streams |
| `artworkUri` | Uri? | Artwork location |
| `thumbnailUri` | Uri? | Small cached artwork thumbnail (preferred for lists/mini-player) |
| `dominantColor` | int? | Dominant ARGB color from artwork |
| `secondaryColor` | int? | Secondary ARGB color from artwork |
| `waveformPeaks` | List<double>? | Normalized RMS peaks (0.0–1.0) for waveform seekbar |
| `isExplicit` | bool | Explicit content flag |
| `isLiveStream` | bool | Infinite-duration live radio broadcast |

Methods: `copyWith()`, `==` (compares `id` + `sourceId`), `hashCode`, `toString()`.

#### PlaybackSnapshot (`models/playback.dart`)

Immutable snapshot of engine observable state:

| Field | Type | Description |
|-------|------|-------------|
| `trackId` | String? | Active track id |
| `status` | PlaybackStatus | idle / loading / playing / paused / completed / error |
| `position` | Duration | Current playhead |
| `duration` | Duration | Track duration |
| `buffered` | Duration | Buffered ahead of playhead |
| `error` | String? | Error message when status is error |

`PlaybackStatus` enum: `idle`, `loading`, `playing`, `paused`, `completed`, `error`.

Convenience: `isPlaying` getter, `copyWith()`.

#### AudioSourceItem (`models/playback.dart`)

Queue entry handed to the audio engine:

| Field | Type | Description |
|-------|------|-------------|
| `trackId` | String | Domain track id |
| `uri` | Uri | Local file or remote stream |
| `isRemote` | bool | Whether source requires network |
| `headers` | Map<String,String> | Optional HTTP headers for libmpv |

`AudioQuality` enum: `low`, `medium`, `high`, `lossless`.

#### QueueSnapshot (`models/queue.dart`)

Immutable view of queue in playback order:

| Field | Type | Description |
|-------|------|-------------|
| `tracks` | List<Track> | Tracks in playback order |
| `currentIndex` | int | Current position (-1 when empty) |
| `repeatMode` | RepeatMode | off / all / one |
| `shuffleEnabled` | bool | Whether shuffle is on |

Getters: `isEmpty`, `length`, `currentTrack`, `hasNext`, `hasPrevious`.

#### Playlist (`models/playlist.dart`)

User-defined playlist of tracks:

| Field | Type | Description |
|-------|------|-------------|
| `id` | String | Stable playlist id |
| `name` | String | Display name |
| `tracks` | List<Track> | Tracks in playlist order |
| `createdAt` | DateTime? | Creation timestamp |
| `updatedAt` | DateTime? | Last modification timestamp |

Getters: `length`, `isEmpty`. Methods: `copyWith()`, `==`, `hashCode`, `toString()`.

#### LyricsPayload (`models/lyrics.dart`)

Parsed lyrics for a track:

| Field | Type | Description |
|-------|------|-------------|
| `lines` | List<LyricLine> | Timed lines |
| `hasWordSync` | bool | Whether lines carry word-level timings |
| `plainText` | String? | Unsynchronized fallback text |
| `source` | String? | Provider that supplied lyrics |
| `displayMode` | LyricsDisplayMode | Current display mode |

`LyricLine`: `start`, `end?`, `text`, `words` (List<LyricWord>), `romanized?`, `translated?`.

`LyricWord`: `start`, `end`, `text`.

`LyricsDisplayMode`: `original`, `romanized`, `translated`, `withSupplements`.

Getter: `isEmpty`.

#### DspProfile (`models/playback.dart`)

DSP settings applied to the engine:

| Field | Type | Default | Description |
|-------|------|---------|-------------|
| `eqBands` | List<EqBand> | [] | Parametric EQ bands |
| `loudnessNormalization` | bool | false | EBU R128 / ReplayGain normalization |
| `limiter` | bool | true | Anti-clipping limiter |
| `crossfade` | Duration | Duration.zero | Crossfade duration; zero = gapless |
| `playbackSpeed` | double | 1 | Playback rate multiplier |
| `replayGainMode` | ReplayGainMode | smart | Smart ReplayGain mode |
| `bitPerfect` | bool | false | Exclusive bit-perfect passthrough |
| `silenceTrimmer` | bool | false | Trim leading/trailing silence |

`EqBand`: `frequencyHz`, `gainDb`, `q` (default 1).

`EqPreset` enum: `flat`, `bassBoost`, `vocal`, `studio`, `lateNight` — each with hardcoded 10-band gain curves at ISO center frequencies [31.25, 62.5, 125, 250, 500, 1000, 2000, 4000, 8000, 16000] Hz.

`ReplayGainMode` enum: `off`, `track`, `album`, `smart`.

Method: `effectiveReplayGainMode({isShuffled, currentAlbum, adjacentAlbum})` — resolves smart mode to track/album based on context.

#### SleepTimerPlan (`models/sleep_timer.dart`)

Pure, clock-driven sleep-timer plan:

- `SleepTimerPlan.timed(start, duration, {fadeWindow})` — fixed-duration plan firing at `start + duration` with logarithmic volume taper across fadeWindow.
- `SleepTimerPlan.endOfTrack()` — pauses on next track transition.

Methods: `remaining(now)`, `hasElapsed(now)`, `volumeFactor(now)` (−60 dB logarithmic ramp).

#### LayoutConfig (`models/layout_config.dart`)

User-configurable layout preferences for Home and Library screens:

- `homeSections` / `librarySections`: `Map<String, LayoutSectionConfig>`
- `LayoutSectionConfig`: `id`, `label`, `visible`, `order`
- Factory `defaults()` — 8 home sections (Pinned, Jump Back In, Quick Picks, On Rotation, Listening Pulse, Sonic Mixes, AI Picks, Auto-Suggested Online) and 8 library sections (Recently Played, Most Played, Tracks, Albums, Artists, Playlists, Folders).
- Methods: `toJson()`, `fromJson()`, `visibleHomeSections`, `visibleLibrarySections`, `copyWith()`.

#### ListeningStats (`models/listening_stats.dart`)

Aggregate listening statistics computed from `PlayHistoryEntry` records:

| Field | Type | Description |
|-------|------|-------------|
| `totalPlays` | int | Total playback events |
| `totalDuration` | Duration | Total listening time |
| `uniqueTracks` | int | Distinct tracks played |
| `uniqueArtists` | int | Distinct artists played |
| `topTracks` | List<TrackPlay> | Top 10 tracks by play count |
| `topArtists` | List<ArtistPlay> | Top 10 artists by play count |
| `playsPerDay` | Map<String,int> | Play count per ISO date |
| `firstPlayAt` | DateTime? | First recorded play |
| `lastPlayAt` | DateTime? | Most recent play |
| `averageMinutesPerPlay` | double | Average per play |

Factory: `fromEntries({entries, tracksById, periodDays})`.

#### BackupMetadata (`models/backup_metadata.dart`)

Metadata describing a backup archive:

| Field | Type | Description |
|-------|------|-------------|
| `version` | int | Backup format version |
| `createdAt` | DateTime | When created (UTC) |
| `schemaVersion` | int | DB schema version |
| `trackCount` | int | Number of tracks |
| `playlistCount` | int | Number of playlists |
| `playCount` | int | Total play events |
| `includesArtwork` / `includesLyrics` / `includesWaveforms` | bool | Content flags |
| `deviceCount` | int | Number of device DSP profiles |

#### PluginManifest (`models/plugin.dart`)

Declared metadata and permissions for a source plugin:

| Field | Type | Description |
|-------|------|-------------|
| `id` | String | Stable plugin id |
| `name` | String | Display name |
| `version` | String | Semantic version |
| `capabilities` | Set<PluginCapability> | Declared capabilities |
| `allowedDomains` | Set<String> | HTTP/cookie domains plugin may access |
| `author` | String | Plugin author |
| `isExternal` | bool | Whether external sandboxed extension |
| `configSchema` | List<PluginConfigField> | Declarative config schema |

`PluginCapability` enum: `contentResolver`, `chartProvider`, `lyricsProvider`, `searchSuggestionProvider`, `contentImporter`, `liveStreamProvider`, `scrobbler`, `metadataProvider`, `audioSource`.

`PluginConfigField`: `key`, `label`, `type` (text/url/secret/toggle/select), `required`, `defaultValue`, `hint`, `options`.

`PluginManifest.fromJson()` — tolerates multiple JSON shapes (Mornye `.sflx`, native manifests).

`ResolvedStream`: resolved playable stream with `url`, `protocol`, `headers`, `expiresAt`, `quality`, `codec`, `bitrateKbps`, `sampleRateHz`, `isLive`, `mirrors`.

`StreamProtocol` enum: `progressive`, `hls`, `dash`, `icecast`.

#### Other Models

- `PlayHistoryEntry` (`contracts/play_history_repository.dart`): `trackId`, `sourceId`, `playedAt`, `durationPlayed`.
- `PersistedQueue` (`contracts/queue_repository.dart`): `tracks`, `activeIndex`, `position`, `shuffleEnabled`, `repeatMode`.
- `CacheStats` (`models/cache_stats.dart`): `libraryBytes`, `streamCacheBytes`, `artworkCacheBytes`, `orphanBytes`, `orphanCount`.
- `PlaybackProgressInterpolator` (`models/playback_progress.dart`): frame-rate-independent playhead projection; `project({anchorPosition, elapsedSinceAnchor, speed, duration, isPlaying})`.
- `playback_audio_math.dart`: `playbackCrossfadeGains(progress)` (equal-power cos/sin), `playbackNormalizationGainDb(gainDb)`, `playbackNormalizationGainMb(gainMb)`.
- `LyricsProvider` (`models/lyrics_provider.dart`): `name`, `type`, `priority`, `enabled`. `LyricsProviderType`: `embedded`, `sidecar`, `online`, `cache`.

### 5.2 Contracts / Interfaces

All in `src/contracts/`.

#### AudioEngine (`audio_engine.dart`)

```dart
abstract interface class AudioEngine {
  Stream<PlaybackSnapshot> get stateStream;
  PlaybackSnapshot get currentState;
  Future<void> loadQueue(List<AudioSourceItem> items, {int initialIndex = 0, Duration startAt = Duration.zero});
  Future<void> play();
  Future<void> pause();
  Future<void> stop();
  Future<void> skipToNext();
  Future<void> skipToPrevious();
  Future<void> seek(Duration position);
  Future<void> setDspChain(DspProfile profile);
  Future<void> setAudioOutputDevice(String? deviceId);
  Future<void> setVolume(double volume);  // 0–1000 percent
  Future<void> dispose();
}
```

#### MusicProviderPlugin (`music_provider_plugin.dart`)

```dart
abstract interface class MusicProviderPlugin {
  PluginManifest get manifest;
  Future<List<Track>> searchTracks(String query, {int limit = 25});
  Future<ResolvedStream> resolveStream(String providerTrackId, {AudioQuality preferred = AudioQuality.high});
  Future<LyricsPayload?> fetchLyrics(Track track);
  Future<List<Track>> fetchChartOrFeed(String feedId);
}
```

#### LibraryRepository (`library_repository.dart`)

```dart
abstract interface class LibraryRepository {
  Future<List<Track>> allTracks();
  Future<List<Track>> search(String query, {int limit = 50});
  Future<void> upsertTracks(Iterable<Track> tracks);
  Future<void> removeTrack(String trackId);
  Future<void> updateTrackDuration(String trackId, Duration duration);
}

abstract interface class LyricsRepository {
  Future<LyricsPayload?> read(Track track);
  Future<void> write(Track track, LyricsPayload lyrics);
  Future<void> writeMiss(Track track, {required DateTime at});
}
```

#### QueueRepository (`queue_repository.dart`)

```dart
abstract interface class QueueRepository {
  Future<PersistedQueue?> read();
  Future<void> write(PersistedQueue queue);
  Future<void> clear();
}
```

#### PlaylistRepository (`playlist_repository.dart`)

```dart
abstract interface class PlaylistRepository {
  Future<List<Playlist>> allPlaylists();
  Future<Playlist?> playlist(String id);
  Future<Playlist> createPlaylist(String name);
  Future<bool> renamePlaylist(String id, String newName);
  Future<bool> deletePlaylist(String id);
  Future<bool> setTracks(String playlistId, List<Track> tracks);
  Future<int> addTracks(String playlistId, List<Track> tracks);
  Future<bool> removeTrack(String playlistId, String trackId);
  Future<bool> reorderTrack(String playlistId, int oldIndex, int newIndex);
}
```

#### PlayHistoryRepository (`play_history_repository.dart`)

```dart
abstract interface class PlayHistoryRepository {
  Future<void> recordPlay(PlayHistoryEntry entry);
  Future<List<PlayHistoryEntry>> recentPlays({int limit = 100});
  Future<Map<String, int>> playCounts();
}
```

#### EmbeddingRepository (`contracts/embedding_repository.dart`)

```dart
abstract interface class EmbeddingRepository {
  Future<void> upsertEmbedding(TrackEmbedding embedding);
  Future<TrackEmbedding?> getEmbedding(String trackId);
  Future<Map<String, List<double>>> allEmbeddings();
  static double cosineSimilarity(List<double> a, List<double> b);
}
```

### 5.3 Queue State Machine

#### QueueController (`src/queue/queue_controller.dart`)

Owns queue order, repeat, shuffle, and current-track transitions.

| Method | Description |
|--------|-------------|
| `setQueue(tracks, {startIndex})` | Replace queue (ignored when locked and active) |
| `restore(tracks, {startIndex, repeatMode, shuffle})` | Restore persisted queue exactly as saved |
| `playAt(index)` | Select track at display index |
| `advance({automatic})` | Move forward; respects RepeatMode.one |
| `previous()` | Move backward |
| `setRepeatMode(mode)` | Change repeat behaviour |
| `setShuffle(enabled)` | Enable/disable shuffle |
| `addNext(track)` | Insert after current |
| `replaceTrack(oldId, replacement)` | Replace in place |
| `addToEnd(track)` | Append to end |
| `insertAt(index, track)` | Insert at display index |
| `insertNext(track)` | Insert immediately after current |
| `replaceUpcoming(upcoming)` | Replace all tracks after cursor |
| `shuffleUpcoming()` | Shuffle only tracks after cursor |
| `clearUpcoming()` | Clear all after cursor |
| `removeAt(index)` | Remove track at index |
| `move(from, to)` | Move track in display order |
| `setLocked(value)` | Enable/disable queue lock guard |

Properties: `snapshot`, `changes` (Stream<QueueSnapshot>), `currentTrack`, `isLocked`.

#### PlaybackCoordinator (`src/queue/playback_coordinator.dart`)

Binds queue state machine, audio engine, and crash-safe checkpoint.

Key methods:
- `restore()` — restores last checkpoint, parks playback at saved position, never autoplays
- `playAt(index)` — loads and plays queue entry at index
- `next()` / `previous()` — advance/retreat
- `togglePlayPause()` — toggles transport, loads current queue entry first when idle
- `seek(position)`, `setDspProfile(profile)`, `setAudioOutputDevice(deviceId)`
- `flush()` — writes checkpoint now
- `refreshLyrics()` — re-fetches lyrics for current track
- `applyLyricsOverride(track, lyrics)` — persists and emits manually-fetched lyrics
- `dispose({disposeEngine})` — releases subscriptions

Internal: `_onEngineState(snapshot)` handles track transitions, lyrics loading, duration self-healing, sleep timer end-of-track, error recovery, skip guard. `_recoverExpiredTrack()` refreshes expired/403/410 remote streams. `_writeCheckpoint()` persists queue every 5 seconds.

Properties: `engine`, `queueRepository`, `libraryRepository`, `lyricsRepository`, `queue` (QueueController), `currentState`, `lyrics` (Stream<LyricsPayload?>), `currentLyrics`, `quarantinedTrackIds`, `skipGuardTripped`, `sleepTimerPlan`, `sleepTimerRemaining`, `isSleepTimerEndOfTrack`, `isSleepTimerFadingOut`, `sleepTimerVolumeStream`.

Sleep timer: `startSleepTimer(duration, {fadeWindow})`, `startEndOfTrackSleepTimer()`, `cancelSleepTimer()`.

### 5.4 Troi Radio (4-Stage Pipeline)

#### RadioRecommender (`src/radio/radio_recommender.dart`)

Pure-Dart 4-stage Troi-style recommendation pipeline:

1. **Seed extraction** — artist, genre, year from seed track
2. **Candidate gathering** — local + optional external feed
3. **Cooldown & already-queued filtering** — removes recently played and queued tracks
4. **Affinity + play-history scoring & top-N selection**

Method: `recommend({seed, candidates, queuedTrackIds, recentHistory, embeddings, limit})` — returns up to `limit` tracks scored by:
- Same artist: +5.0
- Same genre: +3.0, partial match: +1.5
- Year within 3: +1.0
- Play history: +0.5 per play (clamped to 3.0)
- Embedding cosine similarity: sim * 4.0

### 5.5 Error Model & Recovery Policy

#### DomainException (`src/errors/domain_exception.dart`)

Sealed base class for expected domain failures. Subclasses:
- `TrackNotFoundException`
- `PluginSecurityException`
- `PluginNetworkException` (with `statusCode`)
- `QueueException`

#### PlaybackRecoveryPolicy (`src/errors/playback_recovery_policy.dart`)

Pure-Dart failure categorisation and bounded recovery:

`FailureCategory` enum: `token`, `forbidden`, `expired`, `timeout`, `rateLimit`, `network`, `decoder`, `unavailable`, `unknown`.

`RecoveryAction` enum: `retrySameSource`, `refreshUrl`, `switchSource`, `abort`.

`RecoveryBudget`: `maxRequests` (2), `maxAttempts` (3), `maxUrlRefreshes` (2), `deadline` (30s), usage counters, `isExhausted`, `canRefreshUrl`, `copyWith()`, `recordRequest()`, `recordAttempt()`, `recordUrlRefresh()`.

Static methods:
- `categorize(error)` — maps exceptions/HTTP status to FailureCategory
- `decide(category, budget)` — pure function mapping category → RecoveryAction

### 5.6 Services

#### AutoEqParser (`src/services/auto_eq_parser.dart`)

Parses standard AutoEQ / Oratory1990 / Crinacle `.txt` files into `EqBand`s. Returns `AutoEqProfile(preampDb, bands)`.

#### CueSheetParser (`src/services/cue_sheet_parser.dart`)

Parses archival `.cue` sheets into virtual track intervals (75 frames/sec). Returns `List<CueTrackEntry>` with `trackNumber`, `title`, `performer`, `fileName`, `start`, `end`.

#### MultiArtistParser (`src/services/multi_artist_parser.dart`)

Splits collaborative artist credits while protecting canonical duos/bands (Simon & Garfunkel, AC/DC, Earth Wind & Fire, etc.). Methods: `normalizeDisplay(artist)`, `canonicalKey(artist)`, `parse(rawArtist)`.

#### SemanticSearchScorer (`src/search/semantic_search.dart`)

Combines lexical keyword matching (FTS5 / title / artist / album) with cosine similarity over stored embeddings. `rank({query, candidates, queryEmbedding, trackEmbeddings, limit})`.

#### CRDTSync (`src/sync/crdt_sync.dart`)

- `HlcTimestamp` — Hybrid Logical Clock for deterministic conflict-free multi-device sync.
- `OrSet<T>` — Observed-Remove Set CRDT with add-wins semantics via append-only JSONL operation logs.

---

### Motto

> "Local-first core, isolated source plugins, swappable libmpv audio engine."

### Three Independent Axes (never bleed into each other)

| Axis | Description |
|------|-------------|
| **Local-first core** | Library, queue, playlists, playback history all work with zero network. |
| **Isolated source plugins** | Local Files, OpenSubsonic/Navidrome, WebDAV/SMB, Radio Browser, Audius, Internet Archive, YouTube Music (via Piped) run behind one capability-scoped contract. |
| **Swappable audio engine** | UI talks to abstract `AudioEngine`; `libmpv` (`mpv_audio_kit`) is the first implementation, not a hard domain dependency. |

### Non-Negotiable Gates

1. Strict TDD — failing test written first; never weaken an existing assertion.
2. Full gate `verify_all.sh` must pass before release.
3. `core_domain` purity — ZERO Flutter/Drift/FFI/`dart:io` imports.
4. No second UI library — `forui` owns shell/chrome; media widgets are bespoke `CustomPainter`.
5. Atomic commits — tests + implementation + docs in one commit.
6. Dynamic-link `libmpv` (LGPL-3.0+); ship in-app notices; F-Droid compatible.
7. Single source of truth — widgets bind to controllers/`PlaybackSnapshot` streams; no data/engine singletons in widget code.

---

## 2. Monorepo Layout & Module Boundaries

```
packages/
├── core_domain/     # Pure Dart: entities, queue state machine, Troi pipeline,
│                    # repo/plugin interfaces. ZERO Flutter/Drift/FFI/dart:io.
├── core_data/       # Drift SQLite + FTS5, secure storage, M3U8/XSPF parsers,
│                    # Rust FFI bridge.
├── audio_engine/    # mpv_audio_kit wrapper, FFmpeg DSP graph, audio_service,
│                    # MPRIS/SMTC, lyrics waterfall.
├── plugin_host/     # Sandboxed plugin runner, manifest validator, Smart Replace,
│                    # LRCLIB client, Mornye JS/WASM runtime.
├── app_ui/          # forui shell/chrome + bespoke CustomPainter media widgets
│                    # (waveform seekbar, EQ curve, mini-player, synced lyrics).
└── local_ai/        # On-device AI trainer, mood scorer, playlist curator.
rust/
├── audio_indexer/   # lofty + walkdir batch scanner, dedup hash, symphonia RMS peaks,
│                    # YAMNet-style 16D acoustic features, C FFI via serde_json.
└── dsp_helpers/     # optional native DSP helpers
apps/
└── player_app/      # Flutter shell: bootstrap, platform media bridge, native
                     # Android/iOS/Linux/Windows/macOS project folders.
```

### Hard Dependency Rules

- `core_domain` imports only `dart:core`, `dart:async`, `dart:math`, `dart:convert` and its own files.
- Forbidden in `core_domain`: `package:flutter`, `package:drift`, `package:mpv_audio_kit`, `package:media_kit`, `dart:ffi`, `dart:io`.
- `app_ui` never talks to `core_data` or `audio_engine` singletons; binds through controllers.
- Rust never writes SQLite; returns flat buffers/structs for Dart to persist.
- UI baseline: Flutter 3.50.2 / Dart 3.14.2; `forui` pinned exact (0.28.1).

---

## 3. Design System (ADR-0001)

### Decision: `forui` as single shell/chrome design system

Evaluated candidates on 2026-12-07:

| Package | Latest | Requires Flutter | Notes |
|---------|--------|-----------------|-------|
| `forui` | 0.28.1 | >=3.50.0 | Minimal shadcn-style; `FResizable`, context menus, desktop+touch |
| `shadcn_ui` | 0.61.2 | >=3.47.0 | Strong token system; large 0.x surface |
| `shadcn_flutter` | 0.0.55 | >=3.47.0 | No Material dependency; loses `Scaffold`/`Icons.*` |
| `una` | 0.1.2 | >=3.50.0 | Published 2026-12-04; heavy transitive deps |
| `mix` | 2.5.0 | >=3.44.0 | Styling framework, not a component kit |

### Rules

1. Use **`forui`** as the single shell/chrome design system, pinned exactly.
2. Build media widgets **bespoke**: waveform seekbar, 10-band EQ curve, mini-player, word-synced lyrics via `CustomPainter` / `LeafRenderObjectWidget`, driven by `PlaybackSnapshot` and wrapped in `RepaintBoundary`.
3. Use Material **only** for album-art palette extraction (`material_color_utilities`), off the UI isolate, cached per album. No Material widgets in the shell.
4. Do not add a second component/styling system (`mix`, `shadcn_*`, `fluent_ui`, `macos_ui`).
5. Use Impeller fragment shaders (`.frag`) for animated album-art backgrounds instead of unmaintained `mesh_gradient`.

### Consequences

- Desktop layout gets real resizable split panes and denser chrome without fighting Material defaults.
- We own accessibility, focus traversal, keyboard shortcuts, RTL, text scaling, 200% scaling, and semantics for bespoke media widgets. Golden + semantics tests are mandatory.
- `forui` is pre-1.0: pin exact, review changelogs, keep shell usage behind `packages/app_ui` wrappers.
- Material interop for palette extraction adds `material_color_utilities` only, not a second widget system.

### Theme Presets

| Preset | Label | Accent | Background |
|--------|-------|--------|------------|
| `metrolist` | Metrolist Dark | `#38BDF8` (sky) | `#090A0D` |
| `walkmanRetro` | Walkman Retro | `#F59E0B` (Hi-Res gold/amber) | `#0B0B0D` |

---

## 4. Phase Roadmap

| Phase | Window | Deliverables | Exit Criteria |
|-------|--------|--------------|---------------|
| **0 — Validation spike** | Week 1 | `mpv_audio_kit` + custom wake-lock/engine-retention spike; contracts and Drift schema locked; local + OpenSubsonic plugins proven through one queue/EQ pipeline | 30-min screen-off playback, BT disconnect/reconnect, gapless transition, live 10-band EQ, no engine death on Recents swipe |
| **1 — Local-first core** | Weeks 2–4 | Rust `lofty` indexer, waveform peak generator, Drift + FTS5, queue persistence, adaptive shell, M3U8 import/export | 20k-track scan off UI isolate; <10 ms FTS search; queue resumes after process kill |
| **2 — DSP & lyrics** | Weeks 5–6 | 10-band parametric EQ + presets, EBU R128, per-device profiles, 5-tier lyrics waterfall, word-sync karaoke, offset slider | Identical EQ on Android/Linux/Windows; lyrics cache-first with negative TTL |
| **3 — Plugin host & remote** | Weeks 7–9 | `plugin_host` sandbox, first-party OpenSubsonic, Smart Replace, remote caching/offline | Undeclared-domain access rejected; 403 triggers seamless replace |
| **4 — Discovery & hardening** | Weeks 10–12 | Troi radio, offline-scrobble outbox, diagnostics export, CI/CD, beta | Full test pyramid green; F-Droid + desktop artifacts built in CI |

---

## 6. core_data — Data / Persistence Layer

`packages/core_data/lib/core_data.dart` barrel exports all repositories and services.

### 6.1 Drift Schema (All Tables)

`database.dart` — `AppDatabase` with schemaVersion 10, WAL journal mode, foreign keys ON.

| Table | DataClass | Key Columns |
|-------|-----------|-------------|
| `tracks` | `TrackRow` | id (PK), sourceId, uri (unique), title, artist, album, composer, durationMs, mtimeMs, byteSize, audioHash, waveformPeaks (BLOB), lyricsText, artworkUri, thumbnailUri, dominantColor, secondaryColor, genre, year, trackNumber, discNumber, bitrate, sampleRate, format, isExplicit, addedAtMs |
| `queue_entries` | `QueueEntryRow` | positionIndex (PK), trackId (FK → tracks) |
| `playback_session` | `PlaybackSessionRow` | singletonId, activeIndex, positionMs, shuffleEnabled, repeatMode, updatedAtMs |
| `lyrics_cache` | `LyricsCacheRow` | trackSignature (PK), trackId, sourceId, payloadJson, notFoundAtMs, updatedAtMs |
| `scrobble_outbox` | `ScrobbleRow` | id (auto), trackId, sourceId, playedAtMs, durationMs, payloadJson |
| `track_embeddings` | `TrackEmbeddingRow` | trackId (PK), vectorBlob (BLOB), modelVersion, extractedAtMs |
| `playlists` | `PlaylistRow` | id (PK), name, createdAtMs, updatedAtMs |
| `playlist_entries` | `PlaylistEntryRow` | playlistId + positionIndex (composite PK), trackId (FK → playlists) |
| `interaction_events` | `InteractionEventRow` | id (auto), trackId, eventType, reward, hourOfDay, dayOfWeek, moodContext, createdAtMs |
| `ai_model_state` | `AiModelStateRow` | singletonId, stateJson, trainedEventCount, updatedAtMs |
| `device_dsp_profiles` | `DeviceDspProfileRow` | deviceId (PK), profileJson, updatedAtMs |
| `layout_configs` | `LayoutConfigRow` | screenId (PK), configJson, updatedAtMs |
| `installed_plugins` | `InstalledPluginRow` | pluginId (PK), manifestJson, installDirPath, enabled, priorityOrder, configJson, installedAtMs |
| `plugin_repositories` | `PluginRepositoryRow` | url (PK), name, lastSyncedAtMs |

FTS5 virtual table `tracks_fts` on title, artist, album, composer, lyrics_text with triggers for INSERT/DELETE/UPDATE sync.

Migrations v1→v10: added genre/year/track fields (v2), dominantColor (v3), trackEmbeddings table (v4), secondaryColor (v5), playlists/playlistEntries (v6), interactionEvents/aiModelState/deviceDspProfiles (v7), installedPlugins/pluginRepositories (v8), layoutConfigs (v9), thumbnailUri column (v10).

### 6.2 Repository Implementations

#### DriftLibraryRepository (`library_repository.dart`)

Implements `LibraryRepository` + `LyricsRepository`:
- `allTracks()` — ordered by artist, album, title
- `search(query, {limit})` — FTS5 MATCH with escaped query tokens
- `upsertTracks(tracks)` — batch insert on conflict update
- `removeTrack(trackId)`
- `updateTrackDuration(trackId, duration)`
- `read(track)` — lyrics cache read with negative TTL (7 days)
- `write(track, lyrics)` — upsert lyrics payload + denormalized lyricsText on tracks
- `writeMiss(track, {at})` — negative cache entry

Helper: `escapeFtsQuery(query)` — wraps tokens in quotes with `*` prefix for prefix matching.

#### DriftQueueRepository (`queue_repository.dart`)

Implements `QueueRepository`:
- `read()` — joins playback_sessions with queue_entries + tracks
- `write(queue)` — transaction: insertOrIgnore tracks (basic fields only, no waveform blobs), replace queue_entries, upsert playback_session
- `clear()` — delete queue_entries + playback_sessions

#### DriftPlaylistRepository (`playlist_repository.dart`)

Implements `PlaylistRepository`:
- `allPlaylists()` — sorted by updatedAt desc
- `playlist(id)` — single playlist with tracks
- `createPlaylist(name)` — validates non-empty + unique
- `renamePlaylist(id, newName)`, `deletePlaylist(id)`
- `setTracks(playlistId, tracks)` — transaction: upsert tracks, replace entries, update timestamp
- `addTracks(playlistId, tracks)` — appends skipping duplicates
- `removeTrack(playlistId, trackId)`
- `reorderTrack(playlistId, oldIndex, newIndex)`

#### DriftPlayHistoryRepository (`play_history_repository.dart`)

Implements `PlayHistoryRepository`:
- `recordPlay(entry)` — insert into scrobble_outbox
- `recentPlays({limit})` — newest first
- `playCounts()` — counts grouped by trackId

#### DriftLyricsRepository (`lyrics_repository.dart`)

Implements `LyricsRepository`:
- `read(track)` — cache hit with negative TTL expiry
- `write(track, lyrics)` — upsert payload + denormalized text
- `writeMiss(track, {at})` — negative entry with timestamp
- `negativeTtl = Duration(days: 7)`

#### DriftEmbeddingRepository (`embedding_repository.dart`)

Implements `EmbeddingRepository`:
- `upsertEmbedding(embedding)` — stores Float32List as BLOB
- `getEmbedding(trackId)`
- `allEmbeddings()` — map of trackId → vector

#### DriftDeviceDspRepository (`device_dsp_repository.dart`)

- `saveForDevice(deviceId, profile)` — JSON-encoded DSP profile per device
- `loadForDevice(deviceId)` — decodes back to DspProfile

#### DriftLayoutRepository (`layout_repository.dart`)

- `save(screenId, config)` — JSON-encoded LayoutConfig
- `load(screenId)` — returns defaults if none saved

#### DriftPluginStore (`plugin_store.dart`)

- `saveInstalled(record)`, `allInstalled()`, `installed(pluginId)`, `setEnabled`, `setPriorityOrder`, `saveConfig`, `removeInstalled`
- `saveRepository(record)`, `allRepositories()`, `removeRepository`

#### DriftScrobbleRepository (`scrobble_repository.dart`)

Offline-first queue for ListenBrainz / Last.fm scrobbles:
- `enqueuePlay(track, {playedDuration, at})` — qualifies if played >= 4 min or >= 50% of track
- `pendingBatch({limit})` — oldest first
- `markSubmitted(ids)` — delete submitted scrobbles

#### DriftAiStateRepository (`ai_state_repository.dart`)

- `recordEvent({trackId, eventType, reward, hourOfDay, dayOfWeek, moodContext, at})`
- `recentEvents({limit})`
- `saveModelState(stateJson, {trainedEventCount})`
- `loadModelState()`

#### BackupRepository (`backup_repository.dart`)

- `exportToFile(path)` — JSON archive `.mplaybackup` with magic `MORNYE_BACKUP_V1`, all 15 tables, BackupMetadata
- `importFromFile(path)` — validates magic, upserts all rows
- `listBackups(directory)` — lists `.mplaybackup` files sorted by modified desc

### 6.3 Rust FFI Bridge

#### RustIndexerLibrary (`rust_indexer_ffi.dart`)

Opaque handle to loaded `libaudio_indexer.<ext>`:
- `load({libraryPath})` — tries explicit path, platform candidates (`libaudio_indexer.dylib` on macOS/iOS, `audio_indexer.dll` on Windows, `libaudio_indexer.so` on Android/Linux), then `DynamicLibrary.process()`
- `_lib` — underlying `DynamicLibrary`

#### RustIndexerFfi (`rust_indexer_ffi.dart`) — implements `ThumbnailBackend`

C FFI bindings for `audio_indexer` native library:

| Method | Native Symbol | Description |
|--------|--------------|-------------|
| `bind()` | — | Resolves all function pointers via `lookupFunction` |
| `indexFile(path, {thumbDir})` | `audio_indexer_index_file` | Index single file, returns Track with thumbnailUri |
| `computeCoverHash(coverArt)` | `audio_indexer_compute_cover_hash` | SHA-256 hex digest of cover art bytes |
| `generateThumbnail(coverArt, thumbDir)` | `audio_indexer_generate_thumbnail` | 256×256 JPEG thumbnail, returns path |
| `supportedExtensions()` | `audio_indexer_supported_extensions` | JSON array of extensions |
| `thumbnailSize` | `audio_indexer_thumbnail_size` | Returns 256 |
| `thumbnailQuality` | `audio_indexer_thumbnail_quality` | Returns 82 |

Memory management: `_allocateUtf8()`, `_allocateBytes()`, `_cStringToDart()` (auto-frees), `_parseFfiJson()` — parses `{"ok": {...}}` / `{"err": {...}}` envelopes.

`_trackFromJson(json)` — converts FFI JSON to domain `Track` including `waveformPeaks` (byte/255.0 normalization), `thumbnailUri`, `dominantColor`.

`RustIndexerException(code, message)` — thrown on FFI error responses.

#### ThumbnailCache (`thumbnail_cache.dart`)

Deduplicated on-disk thumbnail cache:
- `putIfAbsent(bytes)` — returns cached URI or generates 256×256 JPEG
- Files named by content hash (`sha256` or native cover hash)
- Native path delegates to `ThumbnailBackend.generateThumbnail()`; pure-Dart `image` package fallback (`copyResizeCropSquare`, `encodeJpg` quality 82)
- Getters: `thumbnailSize`, `thumbnailQuality`

#### ArtworkThumbnailBackfill (`artwork_thumbnail_backfill.dart`)

- `backfillMissing({limit})` — finds tracks with `artworkUri` but no `thumbnailUri`, generates thumbnails, updates DB

#### RustIndexerService (`rust_indexer_service.dart`)

- `indexFile(path)` — indexes single file via FFI, persists to Drift
- `scanDirectory(root, {batchSize, onProgress})` — scans all supported audio files in batches
- `_isSupported(extension)` — prefers native extension list, falls back to hardcoded set

### 6.4 Codecs, Caches, Backups

#### PlaylistCodec (`playlist_codec.dart`)

Bidirectional `.m3u8` and `.xspf` playlist serializer/parser:
- `toM3u8(playlist, {baseDir})` / `parseM3u8(content, {baseDir})`
- `toXspf(playlist, {baseDir})` / `parseXspf(xml, {baseDir})`
- Relative path portability via `baseDir`

#### PlaylistShareCodec (`playlist_share_codec.dart`)

Encodes/decodes cross-source playlists into `mplay://playlist/` URI payload (Zlib-compressed, base64Url):
- `encode({playlist, tracks})` — compact JSON with name, title, artist, album, duration, ISRC
- `decode(encoded)` — returns `(name, tracks)`

#### LyricsCodec (`lyrics_codec.dart`)

- `lyricsSignature(track)` — `artist|title|durationSeconds`
- `encodeLyrics(lyrics)` / `decodeLyrics(source)` — JSON round-trip for LyricsPayload

#### StorageAnalyzer (`storage_analyzer.dart`)

- `analyze({libraryDir, streamCacheDir, artworkCacheDir, activeCacheKeys})` — `StorageUsageReport` with library/stream/artwork/orphan bytes
- `cleanOrphans(report)` — deletes orphaned files, returns freed bytes

#### SecureCredentialStore (`secure_credential_store.dart`)

- `OpenSubsonicCredentials` — baseUrl, username, token, salt
- `CredentialStore` interface — save/load/clear OpenSubsonic
- `FileCredentialStore` — owner-only (0600) file-backed storage

#### DownloadManager (`download_manager.dart`)

- `DownloadStatus` enum: queued, resolving, downloading, completed, failed
- `DownloadTaskState` — immutable snapshot with progress
- `download(track)` — resolves stream, streams to `.part` file, atomically commits, imports into library as `sourceId: 'local'`
- Progress emitted via `states` stream (1% granularity)
- `dispose()` — closes HTTP client and stream

#### LibraryFolderWatcher (`library_watcher.dart`)

Debounced file-system watcher:
- `start(rootPath)` — watches recursive directory changes for audio extensions
- `stop()` — cancels subscription
- Debounce: 650ms

#### LibraryScanner (`library_scanner.dart`)

- `scanDirectory(rootPath, {onBatch})` — recursive Dart file scanner, batches of 50
- `runInIsolate(rootPath, {onBatch})` — runs scan on background isolate via `Isolate.spawn`

---

## 7. audio_engine — Playback & OS Shell

`packages/audio_engine/lib/audio_engine.dart` barrel exports:
- `src/artwork/itunes_artwork_client.dart`
- `src/engine/dsp_chain.dart`
- `src/engine/mpv_audio_engine.dart`
- `src/engine/mpv_player.dart`
- `src/engine/snapshot_throttler.dart`
- `src/lyrics/lrclib_client.dart`
- `src/lyrics/lyrics_backfill_service.dart`
- `src/lyrics/lyrics_waterfall.dart`
- `src/media/audio_service_handler.dart`

### 7.1 AudioEngine Contract

Defined in `core_domain` (`contracts/audio_engine.dart`). The `audio_engine` package provides the concrete implementation `MpvAudioEngine`.

### 7.2 Dual-Deck Gapless Engine (`mpv_audio_engine.dart`)

**Architecture:** Two independent `MpvPlayer` instances (`_deckA`, `_deckB`). While one deck plays, the other is preloaded with the next track at zero volume. On track transition, decks crossfade over `_gaplessCrossfadeDuration` (400ms) and swap roles.

Key methods:
| Method | Description |
|--------|-------------|
| `loadQueue(items, {initialIndex, startAt})` | Loads selected on active deck; preloads next on standby |
| `play()` / `pause()` | Delegates to active deck |
| `stop()` | Cancels crossfade, pauses both decks, clears queue |
| `skipToNext()` | Gapless crossfade to standby; loads following track on new standby |
| `skipToPrevious()` | Falls back to atomic load (no gapless backward) |
| `seek(position)` | Delegates to active deck |
| `setDspChain(profile)` | Applies DSP to both decks |
| `setVolume(volume)` | User volume on active deck only (standby stays at 0 during crossfade) |
| `setAudioOutputDevice(deviceId)` | Applies to both decks |
| `dispose()` | Cancels crossfade, cancels subscriptions, disposes throttler and both decks |

Crossfade: `_crossfadeToStandby()` ramps active volume 100→0 and standby 0→100 over 20 steps, then swaps `_activeIsA` and pauses the old active deck.

Snapshot handling: `_onPlayerSnapshot()` guards bogus `completed@0/0` as `loading`, maps `MpvPlaybackPhase` to `PlaybackStatus`, auto-advances on end-of-file unless crossfade is in progress.

### 7.3 MpvPlayer Interface & MpvKitPlayer

#### MpvPlayer (`mpv_player.dart`)

Abstract interface free of `mpv_audio_kit` types:

| Method | Description |
|--------|-------------|
| `snapshots` / `currentSnapshot` | Normalized state stream |
| `openAll(items, {initialIndex, startAt})` | Replace queue |
| `openItemAtomic(item, {startAt, play})` | Single loadfile replace |
| `jump(index)` | Jump to queue index |
| `clearQueue()` | Clear and unload |
| `play()` / `pause()` / `seek(position)` | Transport |
| `applyEffects(effects, {playbackSpeed})` | DSP rack |
| `setAudioDevice(deviceId)` | Output device |
| `setVolume(volume)` | 0–1000 percent |
| `dispose()` | Release native resources |

`MpvPlayerSnapshot`: `trackId`, `phase` (idle/loading/buffering/playing/paused/completed), `position`, `duration`, `buffered`, `error`.

`MpvEffect` sealed class: `MpvEqEffect`, `MpvLoudnormEffect`, `MpvLimiterEffect`, `MpvRawEffect`.

#### MpvKitPlayer (`mpv_kit_player.dart`)

`MpvPlayer` backed by `mpv_audio_kit` / libmpv. Wraps `PlayerApi`, subscribes to playbackState/position/duration/buffer/playlist/error streams, publishes normalized `MpvPlayerSnapshot`. Maps `MpvEffect` to native `AudioEffect` (EqualizerEffect, LoudnormEffect, AlimiterEffect, RawAudioEffect).

### 7.4 DSP Chain & Effects (`dsp_chain.dart`)

`DspChain.fromProfile(profile)` — converts domain `DspProfile` to native-agnostic effect stages:
- Bit-perfect: no effects, speed 1.0
- Otherwise: EQ bands → silence trimmer (raw effect) → loudnorm → limiter

### 7.5 Snapshot Throttler (`snapshot_throttler.dart`)

Rate-limits playback snapshots at 20fps (50ms default). First snapshot in a window emitted immediately; later ones coalesced. `add(immediate: true)` bypasses pending for control actions (play/pause/seek).

### 7.6 audio_service / MPRIS / SMTC Bridge (`audio_service_handler.dart`)

`AudioServiceHandler extends BaseAudioHandler` — mirrors `engine.stateStream` to OS media session:
- Android: foreground notification + hardware media keys
- Linux: MPRIS via `audio_service_mpris`
- Windows: SMTC via `smtc_windows`
- macOS/iOS: audio_service

Maps `PlaybackStatus` → `AudioProcessingState`, exposes skip/play/pause controls, publishes `MediaItem` from `mediaItemFor(trackId)` callback.

### 7.7 Lyrics Waterfall (5-Tier) (`lyrics_waterfall.dart`)

Enforces strict local-first order:
1. SQLite `lyrics_cache` (handled by `PlaybackCoordinator`)
2. Embedded audio tags (`USLT`/`LYRICS`) via `embeddedLyricsReader`
3. Adjacent sidecar `.elrc` / `.lrc` files
4. LRCLIB `/api/get` (`±2s`)
5. LRCLIB `/api/v2/search` & `/api/search`

`LyricsWaterfall.fetch(track)` — runs through tiers, returns first non-null result.
`LyricsWaterfall.parseContent(raw, {source})` — parses LRC, enhanced ELRC (`<mm:ss.xx>word`), or plain lyrics into `LyricsPayload` with word-level sync support.

### 7.8 LRCLIB Client (`lrclib_client.dart`)

- `fetch(track)` — `/api/get` first (artist + title + duration), then `/api/v2/search`, then `/api/search`, then `/api/search?q=title`
- `normalize(value)` — strips domains, parentheticals, file extensions, `feat.` credits, lowercases
- `_parseGetResponse(map)` — handles `syncedLyrics`, `lyrics`, `plainLyrics`, `instrumental` flag
- `_parseLrc(lrc)` — parses `[mm:ss.xx]` tags into `LyricLine` list

### 7.9 Lyrics Backfill Service (`lyrics_backfill_service.dart`)

- `backfillMissing(tracks, {onProgress})` — fetches online lyrics for tracks missing cache, writes hits and negative misses
- `searchAndCache(track, {customTitle, customArtist})` — manual LRCLIB search with caching

### 7.10 iTunes Artwork Client (`itunes_artwork_client.dart`)

- `fetch(track)` — queries iTunes Search API, returns 600×600 poster URI or null. Only invoked with explicit online artwork consent.

---

## 8. plugin_host — Sandboxed Plugin System

`packages/plugin_host/lib/plugin_host.dart` barrel exports all plugin modules.

### 8.1 PluginHost & Security (`plugin_host.dart`)

Capability-gated host for `MusicProviderPlugin` instances with per-call timeout budgets and Smart Replace cross-plugin stream failover.

| Method | Description |
|--------|-------------|
| `register(plugin, {enabled})` | Register a plugin |
| `unregister(pluginId)` | Unregister |
| `setEnabled(pluginId, enabled)` | Toggle plugin |
| `setPriorityOrder(pluginIds)` | Configure failover priority |
| `searchAll(query)` | Search across enabled plugins |
| `resolveWithFailover(track, {smartReplaceEnabled})` | Resolve with cross-plugin failover |

`_orderedEntries` getter — yields plugins in priority order, then registration order.

`_canSearchMetadata(manifest)` / `_canResolveAudio(manifest)` — capability checks.

### 8.2 Allowlisted HTTP Client (`plugin_security.dart`)

`AllowlistedHttpClient extends http.BaseClient` — restricts all outbound HTTP to explicit domain allowlist from plugin manifest. Throws `PluginSecurityException` for undeclared hosts.

### 8.3 Built-in Plugins

| Plugin | ID | Capabilities | Description |
|--------|----|-------------|-------------|
| `LocalLibraryPlugin` | `local` | contentResolver, chartProvider | Built-in, backed by `LibraryRepository` |
| `OpenSubsonicPlugin` | `opensubsonic` | contentResolver, chartProvider | OpenSubsonic / Navidrome with token auth |
| `JellyfinPlugin` | `jellyfin` | contentResolver, chartProvider, lyricsProvider, contentImporter | Jellyfin / Emby with X-Emby-Token |
| `WebDavPlugin` | `webdav` | contentResolver, contentImporter | WebDAV / Nextcloud with Basic auth |
| `InternetArchivePlugin` | `internet_archive` | contentResolver, chartProvider | Keyless public-domain audio |
| `RadioBrowserPlugin` | `radio_browser` | liveStreamProvider, chartProvider, searchSuggestionProvider | Community live radio directory |
| `AudiusPlugin` | `audius` | contentResolver, chartProvider | Keyless public streaming |
| `YtMusicPlugin` | `ytmusic` | contentResolver, metadataProvider, audioSource, chartProvider, searchSuggestionProvider | YouTube Music via Piped/Invidious |

All non-local plugins use `AllowlistedHttpClient` and `NoLyricsPluginMixin` (lyrics return null).

### 8.4 Mornye JS/WASM Runtime & FFI Engine

#### MornyeExtensionRuntime (`mornye_runtime_adapter.dart`)

Runs a Mornye `.sflx` JavaScript extension behind a `MusicProviderPlugin` facade. Hooks invoked lazily: `search`, `getStreamUrl`, `download`. Host services injected: `http.get` (via `SandboxHttpBridge`), `storage.get/set`, `atob/btoa`, `URL`.

#### MornyeHostServices

- `httpGet(url, {headers})` — domain-checked HTTP GET
- `storageGet(key)` / `storageSet(key, value)` — plugin-scoped KV store
- `storage` — snapshot for persistence

#### MornyeJsEngine (interface)

- `load(source, host)` — evaluate source, install host globals
- `invoke(hook, args)` — invoke registered hook
- `dispose()` — release engine

#### MornyeFfiEngine (`mornye_ffi_engine.dart`)

Native FFI bindings to `rust/mornye_js` C ABI:
- `mornye_js_create` / `mornye_js_load` / `mornye_js_invoke`
- `mornye_js_has_extension` / `mornye_js_set_cancelled`
- `mornye_js_logs` / `mornye_js_free_string` / `mornye_js_destroy`
- All strings passed as NUL-terminated UTF-8 via `malloc`/`free`

### 8.5 Plugin Health & Smart Replace

#### PluginHealthCounter (`plugin_health_counter.dart`)

Tracks aggregate resolve successes/failures per plugin ID (no track titles/IDs/user data). `formatSummary()` returns `"id: N ok / M fail (category)"`.

#### PluginArchiveInstaller (`plugin_archive_installer.dart`)

- `computeSha256(bytes)` — SHA-256 hex digest
- `rehydrate({manifest, installDirPath})` — reconstruct bundle from extracted files
- `installFromUrl({downloadUrl, expectedSha256, installRoot})` — download, verify, extract `.mplug` ZIP

#### PluginRepositoryClient (`plugin_repository_client.dart`)

- `isManifestSecurityValid(manifest)` — rejects wildcard domains
- `parseManifestMap(entry, {defaultAuthor, isExternal})` — parses native/Mornye manifest JSON
- `candidateEndpoints(repoUrl)` — resolves GitHub URLs to raw registry endpoints
- `fetchCatalog(repoUrl, {installedVersions})` — fetches and validates plugin catalog

#### SandboxHttpBridge (`sandbox_http_bridge.dart`)

Domain-allowlisted HTTP bridge for sandboxed JS/WASM plugins. `get(rawUrl, {headers})` throws `PluginSecurityException` for undeclared hosts, `PluginNetworkException` for HTTP >= 400.

#### SandboxExternalPlugin (`sandbox_external_plugin.dart`)

Sandboxed `MusicProviderPlugin` backed by extracted `.mplug` bundle + `SandboxHttpBridge`. Hooks: `_onSearch`, `_onResolve`, `_onFetchLyrics`, `_onFetchChart`.

#### LocalStreamProxy (`local_stream_proxy.dart`)

Loopback HTTP proxy (`127.0.0.1:<port>/proxy/<streamId>`) with Range support (`206 Partial Content`) for custom-decrypted/chunk-stitched streams. `seekPrerollStart(resumeAt, {preroll})` computes ~10s early start for container init segment.

---

## 9. app_ui — UI Shell & Media Widgets

`packages/app_ui/lib/app_ui.dart` barrel exports all screens, widgets, themes, and logging.

### 9.1 App Bootstrap & Composition Root

#### MusicPlayerApp (`src/app.dart`)

`StatefulWidget` that owns `PlayerController`, `AppLogger`, `AppErrorHandler`, and `NavigatorKey`:
- `initState()` — creates controller (or uses provided), initializes error handler, requests high refresh rate
- `didChangeAppLifecycleState()` — disposes bridge only on `detached` (never on inactive/paused)
- `dispose()` — cleans up controller, error handler, bridge
- `build()` — `MaterialApp` with `forui` theme, `/logs` route, `AdaptiveShell` home

#### Bootstrap (`apps/player_app/lib/bootstrap.dart`)

Composition root that wires everything together:
- Creates `AppDatabase` (Drift, background isolate), repositories, `ThumbnailCache`
- Creates `MpvAudioEngine(MpvKitPlayer())`, `AppLogger`, `LrclibClient`, `LyricsWaterfall`, `LyricsBackfillService`
- Registers built-in plugins: `LocalLibraryPlugin`, `AudiusPlugin`, `InternetArchivePlugin`, `RadioBrowserPlugin`, `YtMusicPlugin`
- Hydrates installed plugins from `DriftPluginStore`
- Creates `PlaybackCoordinator` with engine, repositories, lyrics fetcher, track refresher
- Creates `PlatformMediaBridge` and initializes `AudioService`
- Creates `PlayerController` with all callbacks (backup, AI state, plugin config, radio scan, lyrics backfill, etc.)
- Defers heavy I/O (queue restore, scan, AudioService init) until after first frame

### 9.2 Adaptive Shell (`src/shell/adaptive_shell.dart`)

`AdaptiveShell` — tab-based navigation shell:
- Destinations: Home, Library, Search, Radio, Plugins, Settings
- Compact (<840dp): bottom nav bar; Wide (≥840dp): sidebar + header
- Desktop (≥1200dp): inspector panel alongside main content
- Tabs lazy-built on first visit (`_visitedTabs`)
- `NowPlayingView` pushed via `SectionMorphRoute` (morph animation from MiniPlayer)
- Keyboard shortcuts: Space (play/pause), M (mute), arrows (±5s seek), Ctrl/Cmd+K (command palette)
- Ambient backdrop wash tinted by active track color

### 9.3 PlayerController (`src/player_controller.dart`)

Central state hub (`ChangeNotifier`). Manages:

**Playback:** `playback` (PlaybackSnapshot), `playbackListenable`, `isPlaying`, `currentTrack`, `queue` (QueueSnapshot), `volume`, `isMuted`, `setVolume()`, `toggleMute()`

**Queue operations:** `playAt()`, `next()`, `previous()`, `toggleShuffle()`, `cycleRepeatMode()`, `removeFromQueue()`, `insertIntoQueue()`, `moveQueueItem()`, `playNext()`, `addToQueue()`, `shuffleUpcoming()`, `clearUpcoming()`, `smoothSequenceQueue()`, `toggleQueueLock()`

**Playback control:** `playTrack()`, `playLibraryTrack()`, `playTracks()`, `startRadio()`, `startSimilarRadio()`

**DSP/Audio:** `dspProfile`, `selectedPreset`, `applyEqPreset()`, `setEqBandGain()`, `setEqBandFrequency()`, `setEqBandQ()`, `setPlaybackSpeed()`, `setLoudnessNormalization()`, `setLimiter()`, `setCrossfade()`, `setAudioOutputDevice()`, `setReplayGainMode()`, `setBitPerfect()`, `setSilenceTrimmer()`, `importAutoEqProfile()`

**Library:** `libraryTracks`, `sortedLibraryTracks`, `setLibraryTracks()`, `setLibrarySortMode()`, `setLibrarySourceFilter()`, `toggleLibraryFormatFilter()`, `setLibraryLosslessOnly()`, `setLibraryAlbumCompleteOnly()`, `clearLibraryFilters()`, `searchLibrary()`, `searchLibraryAsync()`

**AI/Radio:** `aiRecommendations`, `suggestedTracks`, `refreshAiRecommendations()`, `refreshSuggestions()`, `startRadio()`, `maybeAutoFillQueue()`, `getListeningStats()`

**Plugins:** `plugins`, `pluginRepositories`, `catalogPlugins`, `smartReplacePriorityIds`, `savePluginConfig()`, `testPluginConnection()`, `togglePlugin()`, `toggleSmartReplace()`, `configureOpenSubsonic()`, `searchPlugins()`, `scanRadioStations()`, `addRadioStation()`, `removeRadioStation()`

**Lyrics:** `lyrics` (stream), `currentLyrics`, `lyricsProviders`, `setLyricsProviderPriority()`, `toggleLyricsProviderEnabled()`, `reorderLyricsProviders()`, `refreshLyrics()`, `searchLyricsOnline()`, `fetchMissingLyricsOnline()`, `nudgeLyricOffset()`

**Sleep timer:** `startSleepTimer()`, `startEndOfTrackSleepTimer()`, `cancelSleepTimer()`, `sleepTimerRemaining`, `isSleepTimerEndOfTrack`, `isSleepTimerFadingOut`

**Bookmarks / A-B loop:** `addBookmark()`, `clearBookmarks()`, `toggleAbLoopMarker()`, `clearAbLoop()`

**Layout:** `homeLayoutConfig`, `libraryLayoutConfig`, `setLayoutEditMode()`, `setHomeSectionVisible()`, `setLibrarySectionVisible()`, `setHomeSectionOrder()`, `setLibrarySectionOrder()`

**Theme/UI:** `themePreset`, `setThemePreset()`, `setBlurAmbientBackdrop()`, `setDynamicAccentEnabled()`, `setDynamicAccentColor()`, `lerpAccent()`, `activeAccentColor()`, `resolvedArtworkUri()`, `resolvedThumbnailUri()`, `setOnlineArtworkConsent()`

**Backup/Storage:** `onBackupExport`, `onBackupImport`, `onAnalyzeStorage`, `onCleanOrphans`, `onClearArtworkCache`, `onClearLyricsCache`

### 9.4 Screens

| Screen | File | Description |
|--------|------|-------------|
| HomeView | `screens/home_view.dart` | Editorial dashboard: greeting, mood filter pills, Jump Back In bento grid, Quick Picks matrix, On Rotation carousel, Listening Pulse, Sonic Mixes, AI Picks, Auto-Suggested Online |
| LibraryView | `screens/library_view.dart` | Tracks/Albums/Artists/Playlists/Folders tabs, alphabet scrub rail, filter sheet, compact/expanded rows |
| SearchView | `screens/search_view.dart` | Local + online search, scope/entity filters, default offline results |
| NowPlayingView | `screens/now_playing_view.dart` | Full player: artwork hero, waveform seekbar, transport, lyrics/queue/info tabs, drag-to-dismiss |
| RadioScreen | `screens/radio_screen.dart` | Live radio stations, scan controls (genre/country/bitrate), add/remove stations |
| PluginsView | `screens/plugins_view.dart` | Installed/discovered plugins, config drawers, Smart Replace priority |
| SettingsView | `screens/settings_view.dart` | DSP/EQ, output device, crossfade, Subsonic config, appearance |
| LogsView | `screens/logs_view.dart` | Searchable/filterable log feed, clear, export/share |
| AlbumView | `screens/album_view.dart` | Album poster, metadata, Play/Shuffle, numbered tracklist |
| PlaylistView | `screens/playlist_view.dart` | Playlist detail, track management |
| ArtistView | `screens/artist_view.dart` | Artist detail, tracks |
| CacheManagementView | `screens/cache_management_view.dart` | Storage analysis, orphan cleaning |
| BackupRestoreView | `screens/backup_restore_view.dart` | Backup export/import |
| ListeningRewindView | `screens/listening_rewind_view.dart` | Listening stats, top tracks/artists |

### 9.5 Widgets

| Widget | File | Description |
|--------|------|-------------|
| WaveformSeekbar | `widgets/waveform_seekbar.dart` | Studio-grade interactive waveform with playhead, scrub, buffer lane, AB loop markers, bookmarks |
| MiniPlayer | `widgets/mini_player.dart` | Adaptive bottom transport bar; compact: swipeable mini player; desktop: full-width bar |
| EqPanel | `widgets/eq_panel.dart` | 10-band + parametric EQ, preset selector, frequency/Q controls |
| LyricsView | `widgets/lyrics_view.dart` | Karaoke lyrics with word-level highlight, auto-scroll, tap-to-seek, offset nudge |
| TrackArtwork | `widgets/track_artwork.dart` | Artwork image with thumbnail fallback, hero tag support |
| SharedArtworkHero | `widgets/shared_artwork_hero.dart` | Surface-scoped hero morph between MiniPlayer/Home/NowPlaying |
| SonicMap | `widgets/sonic_map.dart` | 2D acoustic embedding starfield projection |
| SpectrumVisualizer | `widgets/spectrum_analyzer.dart` | 24-band spectrum analyzer driven by phase + seed |
| AmbientBackdrop | `widgets/ambient_backdrop.dart` | 4-blob Lissajous mesh gradient painter |
| GenerativeMixCover | `widgets/generative_mix_cover.dart` | Concentric geometric vinyl/wave artwork for Sonic Mix cards |
| SignalPathGraph | `widgets/signal_path_graph.dart` | DSP/hardware stage node diagram |
| CommandPaletteDialog | `widgets/command_palette_dialog.dart` | Ctrl/Cmd+K command launcher |
| SectionMorphRoute | `widgets/section_morph_route.dart` | Morph route from MiniPlayer to NowPlayingView |
| AlphabetScrubRail | `widgets/alphabet_scrub_rail.dart` | Quick alphabet navigation for library |
| AudioEqualizerBars | `widgets/audio_equalizer_bars.dart` | Live equalizer bar indicator |
| GlassSurface | `widgets/glass_surface.dart` | Frosted glass card with accent border |
| StudioSkeleton | `widgets/studio_skeleton.dart` | Loading skeleton placeholders |
| ReachabilityPullDown | `widgets/reachability_pull_down.dart` | One-handed reachability on compact viewports |
| EditorialHeroCarousel | `widgets/editorial_hero_carousel.dart` | Horizontal album carousel |
| ListeningSparkline | `widgets/listening_sparkline.dart` | Activity sparkline chart |
| DesktopInspector | `widgets/desktop_inspector.dart` | Desktop-side panel with lyrics + queue |
| LayoutEditorSheet | `widgets/layout_editor_sheet.dart` | Layout section visibility/order editor |
| SolidPlayIcon | `widgets/solid_play_icon.dart` | Solid play/pause icon |
| MarqueeText | `widgets/marquee_text.dart` | Scrolling text for long titles |
| LyricsProviderPicker | `widgets/lyrics_provider_picker.dart` | Lyrics source priority selector |
| LyricsShareDialog | `widgets/lyrics_share_dialog.dart` | Share lyrics dialog |
| ListeningStatsShareDialog | `widgets/listening_stats_share_dialog.dart` | Share stats dialog |
| TrackActionSheet | `widgets/track_action_sheet.dart` | Track context menu (play next, add to queue, radio, similar) |
| UpNextQueueSheet | `widgets/up_next_queue_sheet.dart` | Up-next queue sheet |
| StatChip | `widgets/stat_chip.dart` | Statistic chip display |

### 9.6 Theme & Palette

#### StudioDarkTheme (`src/theme/studio_dark_theme.dart`)

`PlayerThemePreset` enum: `metrolist`, `walkmanRetro`.

`buildStudioDarkTheme({touch, preset})` — builds `FThemeData`:
- Metrolist: accent `#38BDF8`, background `#090A0D`
- Walkman: accent `#F59E0B`, background `#0B0B0D`
- Tabular figures typography, custom border radius (6–28px + pill)

#### NowPlayingPalette (`src/theme/now_playing_palette.dart`)

- `resolveTint(rawColor)` — clamps saturation (0.35–0.85) and lightness (0.25–0.45)
- `onAccentColor(accent)` — picks black/white with ≥4.5:1 WCAG contrast

### 9.7 Logging & Diagnostics

#### AppLogger (`src/logging/app_logger.dart`)

Wrapper around `Talker`:
- `LogKind` enum: playback, queue, navigation, audio, lyrics, plugin, library, ai, lifecycle, error, general
- `history` — all records newest first
- `levelCounts` — count per level
- `clear()`, `info()`, `warning()`, `error()`, etc.
- `pluginHealthSummaryProvider` — callback for per-plugin health summary

#### ErrorHandler (`src/logging/error_handler.dart`)

Catches and routes exceptions to logger.

#### LogRedaction (`src/logging/log_redaction.dart`)

Secret redaction for log export.

#### LogsView (`screens/logs_view.dart`)

- Filter by level (debug/info/warning/error/critical)
- Search query
- Throttled updates (250ms)
- Clear + export/share via `share_plus`

---

## 10. local_ai — On-Device AI Personalization

`packages/local_ai/lib/local_ai.dart` barrel exports all AI modules.

### LocalAiTrainer (`src/local_ai_trainer.dart`)

Stage 2: Online Two-Tower Taste + LinUCB Contextual Bandit Trainer.

`InteractionType` enum with rewards: complete (1.0), like (1.5), queueAdd (0.8), playlistAdd (0.8), partial (0.3), skipMid (-0.4), skipEarly (-1.0).

`InteractionEvent`: trackId, type, hourOfDay, dayOfWeek, moodContext, rewardOverride.

`AiContext.fromHour()` — 8D feature vector: sin/cos of hour, weekend flag, mood one-hot (focus/chill/energy/lateNight), session tempo trend.

`LocalAiTrainer`: `userTaste` (16D), `contextMatrix` (8×16), `invCovDiag` (16D), `trainedEventCount`, `explorationAlpha`. Methods: `recordInteraction(event, vec)`, `predictAffinity(vec, ctx)`, `reset()`, `toJson()`/`fromJson()`.

### MoodScorer (`src/mood_scorer.dart`)

Stage 1: Calibrated 6-mood acoustic classifier.

Moods: focus, chill, energy, acoustic, lateNight, gems.

16D prior weights per mood covering: tempo, rms, crest, centroid, rolloff, flux, zcr, subBass, mid, air, onset, vocal, priors[4].

`score(embedding)` — logistic probability per mood. `calibrate(embedding, mood, {positive, learningRate})` — online user calibration.

### PlaylistCurator (`src/playlist_curator.dart`)

Stage 3: MMR diversity reranker + Playlist AI Co-Pilot.

`rerankMmr({candidates, affinityScores, embeddings, limit})` — Maximal Marginal Relevance with `lambda=0.76`, `minArtistSpacing=3`.

`suggestBetterSongsForPlaylist({playlistTracks, libraryCandidates, embeddings, affinityScores, skipRates, limit})` — flags weak tracks, suggests replacements.

`PlaylistCopilotResult`: `suggestions` (track + matchScore), `flaggedWeakTracks`.

### LyricsRomanizer (`src/lyrics_romanizer.dart`)

Romanization support for lyrics display.

---

## 11. rust/ — Native Audio Indexer

`rust/audio_indexer/` — `lofty` + `walkdir` batch scanner, `symphonia` RMS peaks, YAMNet-style 16D acoustic features, C FFI via `serde_json`.

### Cargo.toml dependencies

| Dependency | Version | Purpose |
|------------|---------|---------|
| `image` | 0.25 | JPEG/PNG thumbnail generation |
| `sha2` | 0.10 | SHA-256 cover art hashing |
| `lofty` | 0.22 | Audio metadata tag reading |
| `serde` / `serde_json` | 1 | JSON serialization for FFI |
| `symphonia` | 0.5 | Audio decoding, RMS waveform peaks |
| `tract-onnx` | 0.23 | ONNX model inference (YAMNet) |
| `walkdir` | 2.5 | Recursive directory walking |

### lib.rs

`IndexedTrack`: path, title, artist, album, composer, genre, year, track_number, disc_number, duration_ms, sample_rate, bitrate_kbps, bit_depth, channels, format, embedded_lyrics, cover_art, cover_art_hash, thumbnail_path, dominant_color, byte_size, mtime_ms, dedup_hash, waveform_peaks.

`IndexerError`: Io, EmptyFile, UnsupportedOrCorrupt.

### ffi.rs — C FFI Exports

| Export | Description |
|--------|-------------|
| `audio_indexer_index_file(path, thumb_dir)` | Index file, returns JSON track or error |
| `audio_indexer_compute_cover_hash(bytes)` | SHA-256 hex digest |
| `audio_indexer_generate_thumbnail(bytes, thumb_dir)` | 256×256 JPEG, returns path |
| `audio_indexer_supported_extensions()` | JSON extension array |
| `audio_indexer_thumbnail_size()` | Returns 256 |
| `audio_indexer_thumbnail_quality()` | Returns 82 |
| `audio_indexer_into_c_string(s)` / `audio_indexer_free_string(ptr)` | C string memory management |

All exports return `*mut c_char` with JSON `{"ok": {...}}` / `{"err": {...}}` envelopes.

### features.rs

`extract_acoustic_features(samples, sample_rate)` → `[f32; 16]`:
- [0]: tempo_bpm_norm, [1]: rms_energy, [2]: dynamic_crest, [3]: spectral_centroid, [4]: spectral_rolloff, [5]: spectral_flux, [6]: zero_crossing_rate, [7-10]: sub-bass/mid/air ratios, [10]: onset_density, [11]: vocal_prominence, [12-16]: reserved priors

### yamnet.rs

YAMNet ONNX model interface (521 classes).

### Build artifacts

Release cdylib at `rust/target/release/libaudio_indexer.so`. 11 Rust tests pass, clippy `-D warnings` clean.

---

## 12. apps/player_app — Flutter Shell

`pubspec.yaml`: Flutter 3.50+, `forui: 0.28.1`, `material_ui: ^1.1.0`, `audio_service: 0.18.19`, `audio_service_mpris: 0.2.1`, `smtc_windows: 1.1.0`, `drift: ^2.31.0`, `sqlite3_flutter_libs: 0.5.42`, `path_provider: 2.1.6`.

Native folders: `android/`, `ios/`, `linux/`, `macos/`, `windows/`.

`platform_media_bridge.dart` — feeds `PlaybackSnapshot` stream into platform media controls:
- Android/iOS/macOS: `audio_service`
- Linux: `audio_service_mpris`
- Windows: `smtc_windows`

---

## 13. Verification & Gates

Run `./.agents/skills/tdd-guardrail-enforcer/scripts/verify_all.sh` which executes:

| Package | Command |
|---------|---------|
| `core_domain` | `dart analyze --fatal-infos && dart test` |
| `core_data` | `flutter analyze --fatal-infos && flutter test` |
| `audio_engine` | `flutter analyze --fatal-infos && flutter test` |
| `plugin_host` | `dart analyze --fatal-infos && dart test` |
| `app_ui` | `flutter analyze --fatal-infos && flutter test` |
| `rust` | `cargo clippy --all-targets -- -D warnings && cargo test` |

All analyzers must be clean, all tests must pass. `core_domain` purity verified (no forbidden imports).

---

## 14. Device Validation Protocol

See `docs/device_profile_validation.md` and `docs/hardware_verification.md`.

### Android Validation (profile mode)

1. Launch: `flutter run --profile -d <device_id>`
2. Monitor: `adb logcat | grep -E "Choreographer|AudioTrack|SkJpegCodec|Playback:"`
3. Scenarios:
   - **Scroll 463-song Library** — zero skipped frames, ≤256×256 thumbnail decodes
   - **Tap Track in Queue** — single AudioTrack `start`, smooth SectionMorphRoute at 90Hz
   - **Play 0:00 VBR Track** — immediate audio, self-heals duration within ~100ms
   - **Thumbnail Decode** — 256×256 for list art, full-res only on hero

### Android Kill-Switch Check (`docs/hardware_verification.md`)

- `adb shell dumpsys media_session` shows `state=3 (PLAYING)` after screen-off
- `adb shell dumpsys activity services` shows `foreground=true` for AudioService
- BT disconnect pauses; reconnect resumes
- 48-hour kill switch: replace `mpv_audio_kit` with `media_kit` behind `AudioEngine` interface

### Windows SMTC Verification

- Volume flyout / taskbar media controls show track title, artist, album
- Play/pause/next/previous media keys control playback
- Lock screen shows current track
