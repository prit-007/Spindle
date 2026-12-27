# Product Vision, Metrolist UI Blueprint & Hybrid Architecture Plan

## 1. Core Product Vision: Thinning the Line Between Online, Offline & Live Radio

Most music players force users to choose between two worlds:
- **Online-only streamers** (e.g., Metrolist, Spotube): great for discovery and streaming, but weak on local library management, offline-first DSP/metadata, and offline AI recommendations.
- **Offline-only players** (e.g., Namida): fast local indexing and tag/folder discipline, but no seamless online fallback, plugin streaming, or hybrid discovery.

**Spindle's differentiating goal** is to unify all three experiences inside one cohesive, 90 FPS, local-first instrument:
1. **Unified Hybrid Recommendation & Auto-Queue Engine**: A single preference & taste engine (`LocalAiTrainer` + audio embeddings + like/dislike/skip signals + time-of-day context) that powers **both** offline local queues, online plugin queues, and blended online+offline auto-queues.
2. **Full-Metadata Online-to-Offline Downloads**: Any track, album, artist catalog, or playlist streamed from Mornye plugins can be saved on-device with **full metadata** (audio stream, local cover art, sidecar `.lrc` lyrics, and Drift SQLite library persistence) so downloaded tracks behave identically to native local files.
3. **Live Radio Frequencies**: Real-time internet radio stations (`RadioBrowser`, `SomaFM`, custom stream URLs) integrated into the same cohesive player, with live `ICY` track detection and 1-tap **"Find Track"** bridging into local/online playback.
4. **Device-Adaptive 90 FPS UI**: One unified visual language across mobile portrait, mobile landscape (`compactLandscape`), tablet, and desktop (including a YouTube-lyrical-video live lyrics panel in normal desktop view).

---

## 2. Deep Analysis: Why Metrolist Feels Cohesive & Where Our Bottlenecks Were

Studying Metrolist's Compose architecture (`shared/ui/player/`, `shared/ui/components/MiniPlayer.kt`, `desktopApp/ui/`) highlights four structural principles:

| Principle | How Metrolist Achieves It | Current Gap & Action in Spindle |
| --- | --- | --- |
| **Zero-Recomposition Progress Ticks** | Passes `positionMs: () -> Long` and draws progress inside `drawWithCache` / `drawWithContent` + 1px step quantization (`progressStepDelayMs`). | **Fixed / Continuing**: Isolate `playbackListenable` & `_livePositionNotifier` strictly to leaf `ValueListenableBuilder`s (`_MiniCdProgressRingPainter`, `_LyricsMusicProgresser`, `_InstrumentalCountdownBar`). Never rebuild lists or stage containers on 60/90Hz ticks. |
| **One Shared Token & Surface Ladder** | Single `constants` package for corner radii, grid spacing, and thumbnail sizes. | Enforce `StudioTokens` (`#0A0B0E` canvas, `#13151A` tiles, `#1B1E26` elevated surfaces, `1px` `#242832` hairline borders, `12px`/`8px`/`999px` radii) across every screen; zero `BackdropFilter` or per-frame `saveLayer` in scrollables. |
| **In-Place Convenience Without Clutter** | Swipe-to-skip with spring snap-back on `MiniPlayer`, inline active lyric preview over artwork, connected bottom action bar (`PlayerConnectedButtonGroup`), and live docked desktop lyrics drawer. | **Implemented & Expanding**: `MiniPlayer` swipe-to-skip + CD ring, `NowPlayingView` inline active lyric + `np_connected_bar`, `DesktopInspector` live lyrical-video panel, and 1-tap **Save Offline** across Search, Library, Album, Artist, Playlist, Now Playing, and Context Menus. |
| **Thin Online/Offline Boundary** | Streaming-first cache. | **Upgrading Now**: Persist downloaded Mornye plugin tracks directly into Drift SQLite (`libraryRepository.upsertTracks`), download local cover art + sidecar `.lrc` lyrics, and blend online + offline tracks in `maybeAutoFillQueue()`. |

---

## 3. Execution Roadmap

### Phase 1 — Cohesive Player, MiniPlayer & Lyrical Desktop View (Completed)
- `MiniPlayer` horizontal drag translation with spring snap-back + `_MiniCdProgressRingPainter`.
- `NowPlayingView` inline active lyric preview (`np_inline_active_lyric`) + connected pill bar (`np_connected_bar`).
- `LyricsView` interactive `_LyricsMusicProgresser` + `MorphingSquircleIndicator` circular gap countdown ring.
- `DesktopInspector` live `playbackListenable` binding + lyrical-video track header.

### Phase 2 — Full-Metadata Mornye Downloads & Hybrid Auto-Queue (In Progress)
1. **Full-Metadata Download Persistence (`bootstrap.dart`)**:
   - Download audio stream to `<supportDir>/downloads/<safeId>.<ext>`.
   - Download & cache cover art locally to `<supportDir>/downloads/covers/<safeId>.jpg`.
   - Write sidecar `.lrc` lyrics (when available) to `<supportDir>/downloads/<safeId>.lrc`.
   - Upsert the resulting local `Track` into `DriftLibraryRepository` so it persists across restarts with full artwork, tags, and offline searchability.
2. **Hybrid Online + Offline Auto-Queue (`PlayerController.maybeAutoFillQueue`)**:
   - When `isOffline || !hasOnlineSourcesEnabled`: serve pure offline `LocalAiTrainer` + embedding recommendations.
   - When online (`!isOffline && hasOnlineSourcesEnabled`): blend local AI recommendations with Mornye plugin stream recommendations (`_blendOnlineRadioTracks`), respecting liked/disliked tracks, albums, and artists across both sources.
3. **1-Tap Offline UX Across Every Surface**:
   - `SearchView`, `LibraryView`, `HomeView`, `AlbumView`, `ArtistView`, `PlaylistView`, `NowPlayingView`, `TrackActionSheet`, `ItemContextMenu`, and `PluginsView` all expose consistent **Save Offline / Offline Ready** controls and **Offline Mode** filtering.

### Phase 3 — Next Polish Targets
- **Download Queue & Storage Manager**: Surface active/failed downloads and total offline download footprint inside `CacheManagementView` / `PluginsView`.
- **Radio-to-Library Bridge**: Allow 1-tap "Save Track Offline" directly from Radio `ICY` "Find Track" matches.
- **Per-Screen Responsive Density Audit**: Verify zero overflow and consistent `Forui` chrome across `360x800`, `844x390` (`compactLandscape`), `1024x768`, and `1440x900`.
