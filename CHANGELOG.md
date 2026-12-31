# Changelog

All notable changes to Spindle will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.0.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

## [1.6.2] - 2026-12-30

### Added
- **Mornye Multi-Quality Downloads & Progress Rings**: Added `listAvailableStreams` / `resolveDownloadStream` on `MornyeExtensionRuntime` & `PluginHost`, `Download Quality…` picker in `TrackActionSheet`, stream-header & metadata (`codec`/`bitrate`/`sampleRate`) persistence in `bootstrap.dart`, and `DownloadProgressRing` across `TrackDownloadIconButton`, `SaveOfflineBatchButton`, and `NowPlayingView`
- **Sandboxed YouTube `n`-Parameter Evaluator (`mornye_js`)**: Added `MornyeNTransformEvaluator` backed by the Rust `mornye_js` QuickJS-NG isolate and `signatureTimestamp` (`sts`) extraction in `YouTubeCipherSolver`

### Fixed
- **YouTube Music Stream Resolution**: Updated InnerTube clients (`IOS 20.10.4`, `ANDROID_MUSIC 8.10.52` on `music.youtube.com`), forwarded `X-YouTube-Client-Name/Version`, `X-Goog-Visitor-Id`/`visitorData`, and `sts`, stripped desktop `Origin`/`Referer` headers from mobile streams, added 5-minute per-client cooldowns, URL expiry caching, and prefixed ID extraction
- **Stale Playback & Sheet Morph**: Stopped prior local playback in `PlaybackCoordinator` when a remote track fails resolution with no fallback, eliminated per-frame `NowPlayingView` relayout and mid-spring `ClipRRect` unmount in `PlayerSheetContainer`, and disabled QuickJS OS-thread stack-top check (`set_max_stack_size(0)`) in `mornye_js` for Dart isolate thread migration
- **Diagnostics (`LogsView`)**: Pinned Clear all, Copy all, and Export & share buttons in a frozen bottom action bar

## [1.6.1] - 2026-12-30

### Added
- **Shell & Overlay Transitions (`AdaptiveShell` + `PlayerSheetContainer`)**: Replaced `IndexedStack` with a fade-and-scale `Stack` (`_AnimatedTabSlot`) so incoming/outgoing tabs animate smoothly, wrapped `AlbumView`, `RadioScreen`, and `PluginsView` in `AnimatedSwitcher` (`_overlayRouteTransition`), and deferred `PlayerSheetContainer`'s `expandedChild` cold mount until `expandedOpacity > 0.0`
- **Draw-Phase `CinemaLyricStage` & `MorphingSquircleIndicator`**: Moved instrumental bridge progress to `CustomPaint(repaint: progressListenable)`, added `isPlaying` gating, `300ms` entry delay + `200ms` fade-in, and `800ms` `1.0 -> 1.2 -> 0.0` pop-out exit on `_InstrumentalBridgeCard`, and centered the `"Music"` bridge pill with `textAlign`
- **`YtMusicPlugin` Locale, `X-Goog-Visitor-Id` & Infinite Radio Continuations**: Added device `hl`/`gl` forwarding from `Platform.localeName`, captured/sent `X-Goog-Visitor-Id`, parsed `MUSIC_PAGE_TYPE_ALBUM` + `lengthText` in `_panelVideoToTrack`, and added `fetchRadioPage` extracting `nextRadioContinuationData.continuation`

### Fixed
- Guarded `FlutterDisplayMode.setHighRefreshRate()` to Android-only in `MusicPlayerApp` so desktop/test environments no longer log `MissingPluginException`
- Caught unresolvable stream errors in `PlayerController.playTrack` with a warning log instead of throwing an uncaught platform error
- Raised `PerformanceMonitor._frameBudgetMs` to `22.0` ms (`_minSamplesForTrip = 12`) so 60 Hz displays do not falsely engage Lite mode and snap `PlayerSheetContainer`
- Forwarded matching `User-Agent` headers on InnerTube `ResolvedStream` results

## [1.6.0] - 2026-12-30

### Added
- **In-App GitHub Releases Updater, Notifier & Installer**: Added `AppReleaseInfo`, `isNewerSemver`, and `AppUpdateRepository` (`core_domain`), `GitHubReleasesUpdateRepository` (`core_data` with platform/ABI asset matching and SHA-256 verification), `UpdatesSettingsPage` + `in_app_update_banner` (`app_ui`), and Android `spindle_updates` notification channel + `FileProvider` APK install / desktop launcher (`apps/player_app`), all gated by `--dart-define=FDROID=true` (`kIsFdroidBuild`)
- **Single-Surface 120 FPS UI Cohesion**: Replaced route pushes for Now Playing with bounds-morphing `PlayerSheetContainer` (`StudioMotion.playerSheetSpring` + `ExpressiveSquircleClipper`), unified `StudioPageRoute` with origin-aware scaling + `secondaryAnimation` recession + edge-swipe back, added `CollapsingHeroSliverHeader`, `SquigglySeekbar` with `PendingSeekPosition`, and isolated granular `ValueNotifier`s + `AiWorkerIsolate`
- **Draw-Phase Karaoke & Impeller Ambient Shader**: Moved `KaraokeLyricLine` word-progress sweeps into `CustomPaint` with cached `TextPainter` layouts, added `LyricsContrastScrim`, and added the GPU `ambient_mesh.frag` shader with BPM-synced breathing in `EditorialColorBackdrop`
- **Fast-Learning Hybrid AI & YTM `RDAMVM` Radio**: Added 1-interaction `LocalAiTrainer` (entity EWMA posteriors, session momentum, 16D LinUCB, 30-day decay), `OfflineDashboardRanker`, `PlaylistCurator` album mixes, and `/youtubei/v1/next` `RDAMVM` radio with `mornye_js` disk cipher caching
- **Equal-Power / BPM Crossfade & Wi-Fi Preload**: Added equal-power `sin`/`cos` crossfade ramping with BPM/silence-aware scaling, 0s-crossfade next-track stream pre-resolution, `AudioPreloadCache` Wi-Fi pre-caching, and cache-to-library download promotion
- **Documentation**: Updated [README.md](README.md) and [apps/player_app/README.md](apps/player_app/README.md), and added [docs/updater.md](docs/updater.md), [docs/releasing.md](docs/releasing.md), and [docs/plugins.md](docs/plugins.md)

## [1.5.0] - 2026-12-28

### Added
- **Lyrical Music Video Poster (`NowPlayingView` & `CinemaLyricStage`)**: Full-bleed poster stage across all breakpoints (`compactPortrait`, `compactLandscape`, `tablet`, and `desktop`) with auto-hiding cinema chrome, per-track mood presets (`LyricVideoMood`), living cardstock backdrop (`EditorialColorBackdrop`), `JewelCaseDiscStage`, 3D `BackInlayCard`, `CdSpineQueuePanel`, and explicit `Lyrics` · `Queue` · `Info` toggles
- **Bundled SIL OFL 1.1 Editorial Typography**: Bundled `Playfair Display`, `Cormorant Garamond`, and `Montserrat` variable-weight fonts (`packages/app_ui/assets/fonts/`) with explicit `wght` `FontVariation` mapping, Indic/CJK fallback support, and in-app OFL license notices
- **Personal Listening Archive (Drift v15 + `.mplaybackup`)**: Added `TrackArchiveMeta` (`track_archive_meta` table, Drift `schemaVersion => 15`) and `PlayHistoryRepository.firstPlayedAt()` to persist personal liner notes, golden lyric highlights, and lyric video mood overrides across app restarts and `.mplaybackup` export/import with immediate `PlayerController.reloadArchiveAndHistory()` re-hydration
- **Poster Frame PNG Export (`Save Frame PNG`)**: Exports the clean lyrical poster stage (excluding chrome) to Android `Pictures/Spindle/` via `MediaStore` or the desktop `Pictures/Spindle/` directory

## [1.4.0] - 2026-12-27

### Added
- **Unified Mobile & Desktop `MiniPlayer` + Live Lyrics**: Shared CD spindle disc with circular progress ring (`_MiniCdDisc`), horizontal swipe-to-skip with spring snap-back, live synced lyric line (`_MiniPlayerLiveLyric`) on both mobile and desktop, and a 1-click desktop lyrics drawer toggle (`desktop_lyrics_toggle_btn`)
- **Animated Turntable Tonearm Pin & Calm Spin**: `JewelCaseDiscStage` now features an animated tonearm pin (`_TonearmPinPainter`) that swings onto the revolving disc when playing and a calm `12s` revolution speed
- **Lyrics Music Progresser & Gap Countdown Ring**: `LyricsView` adds an interactive `_LyricsMusicProgresser` seek bar with tabular timestamps, `MorphingSquircleIndicator` renders a live circular countdown ring during instrumental breaks, and `DesktopInspector` displays a lyrical-video track header bound to `playbackListenable`
- **Full-Metadata Mornye Plugin Offline Downloads**: Save tracks, albums, artists, and playlists offline (`SaveOfflineBatchButton`, `TrackDownloadIconButton`, `SearchView`, `TrackActionSheet`, `ItemContextMenu`, `NowPlayingView`, `RadioScreen` ICY `Save Track`) with audio, local cover art, sidecar `.lrc` lyrics, and Drift SQLite library persistence
- **Hybrid Online + Offline AI Auto-Queue & Offline Mode**: `PlayerController.maybeAutoFillQueue()` blends local `LocalAiTrainer` recommendations with online Mornye plugin recommendations when online and stays strictly offline when `isOffline` is enabled; `LibraryView` adds an **Offline Ready** filter pill and `HomeView` adds a 1-tap Offline Mode toggle
- **YouTube Cipher & HLS Playback**: Added `YouTubeCipherSolver` and `ANDROID_MUSIC` / `TVHTML5_SIMPLY_EMBEDDED_PLAYER` / `hlsManifestUrl` fallback in `YtMusicPlugin`, plus `PlaybackCoordinator` Smart Replace failover skip-to-next-playable handling
- **Metrolist Feature Ports**: Added `HistoryView`, `PodcastView`, `KeyboardShortcutsOverlay` (`F1`), `EqProfileDialog` (CRUD EQ profiles), `DeviceConnectSheet`, and desktop `ItemContextMenu`
- **Architecture & Product Blueprint**: Added [docs/architecture/VISION_AND_METROLIST_BLUEPRINT.md](docs/architecture/VISION_AND_METROLIST_BLUEPRINT.md)

## [1.3.0] - 2026-12-24

### Added
- **Spotify Wrapped / YouTube Recap Story (`ListeningRecapView`)**: Full-screen 5-slide interactive recap story (`Your Listening Era`, `Your Sound Rhythm`, `#1 Artist Spotlight`, `Top Tracks & Album`, and `Your Taste Fingerprint`) with progress bars, YouTube Music artist portrait, one-tap artist radio, and shareable recap card
- **Daily, Weekly & Monthly Listening Charts (`ListeningChartsView`)**: Dedicated visualization screen reached from `ListeningRewindView` with `Daily`, `Weekly`, and `Monthly` activity trend charts (`CustomPainter`) and Time-of-Day distribution bars
- **AI Taste Intelligence & Non-Destructive Calibration**: `ListeningStats` now merges fuzzy artist variants (e.g. `AR RAHMAN` / `A.R. Rahman`) via `MultiArtistParser.canonicalKey`, tracks per-track/artist/album listening duration, weekly totals, and time-of-day buckets; `PlayerController` surfaces a 1-tap `TasteCalibrationPrompt` that trains `LocalAiTrainer` without interrupting playback
- **YouTube Music Artist Portraits & Like/Dislike Controls**: `YtMusicPlugin.fetchArtistImage` resolves artist portraits via `WEB_REMIX` Artists search; `ArtistView` features an organic circular portrait stage and Like/Dislike artist controls that feed AI radio and auto-queue
- **Like/Dislike Tracks & Virtual Albums + Cross-Source Radio**: Like/Dislike buttons in `NowPlayingView` (with optional previous-track prompt on dislike), `Liked Songs` and `Disliked Tracks` virtual albums in `LibraryView`, album-level Like/Dislike in `AlbumView`, and cross-source online blending in `startRadio` / `startSimilarRadio`

### Fixed
- Desktop 3-panel `NowPlayingView` (`width >= 1024`), desktop seekbar scrubbing (`MouseRegion` + `playback.duration` fallback), and `HomeView` empty-state handling for smaller libraries (`< 20` tracks)
- Improved YouTube Music InnerTube search relevance (`musicCardShelfRenderer` top-result extraction and unfiltered fallback)

## [1.2.0] - 2026-12-24

### Added
- **YouTube InnerTube Streaming**: `YtMusicPlugin` now queries YouTube Music `WEB_REMIX` for search and `ANDROID_VR` / `IOS` for direct audio stream resolution before falling back to Piped/Invidious mirrors
- **Desktop 3-Panel Now Playing**: Widescreen (`>= 1360dp`) renders a 3-panel console (`Up Next` | `Stage` | `Lyrics & Info`) alongside the full-width transport bar
- **Live Radio Broadcast Stage**: Dedicated `RadioBroadcastStage` with FM/DAB tuner dial, `ON AIR` indicator, frequency readout, and equalizer bars for live radio streams
- **Included & Excluded Music Folders**: `LibraryFoldersDialog` now supports Included & Excluded folder tabs, Android `ACTION_OPEN_DOCUMENT_TREE` folder picking, immediate desktop folder rescanning, and visible **Refresh** / **Folders** buttons in `LibraryView`
- **Windows FLAC Metadata & Cover Art Extraction**: Pure-Dart `FlacMetadataReader` (`STREAMINFO`, `VORBIS_COMMENT`, `PICTURE`) wired into `library_scanner.dart` plus executable-directory `audio_indexer.dll` discovery
- **Studio Personalization & Moodwise Theme**: Custom accent swatches, turntable platter finishes (`Pressed Vinyl`, `Brushed Gunmetal`, `Clear Disc`), personalized Listening Room header, smooth moodwise theme color transitions, `StudioPageRoute` transitions, and `StudioMoodWavePainter`
- **Settings Hub & Sub-Pages**: Clean `SettingsView` hub navigating to dedicated `PlaybackSettingsPage`, `AppearanceSettingsPage`, `LibrarySettingsPage`, `SourcesSettingsPage`, and `AiLayoutSettingsPage`
- **Karaoke Countdown & Adaptive Waving Progress**: Live intro, interlude, and outro countdown progress bars in `LyricsView` (replacing Focus mode) and horizontal/vertical `AdaptiveWavingProgressBar`

### Fixed
- `PlaybackCoordinator` no longer throws `Bad state: Track <id> has no resolvable URI.` when advancing, swiping, or auto-completing onto an uncached online track
- Desktop mini-player island volume slider and mute toggle now forward volume changes to `AudioEngine`
- `SearchView` online search debouncing, inline error + Retry action, and 1-tap queue button

## [1.1.1] - 2026-12-24

### Added
- Desktop back/forward navigation history, header toolbar (\`Back\`, \`Forward\`, \`Ctrl+K\` search, \`Inspector\` toggle), \`Alt+Left/Right\`, mouse back/forward buttons, \`Ctrl+1..4\`, \`Ctrl+F\`, \`Ctrl+I\`, \`Escape\`, and right-click context menus on track rows
- Back buttons (\`FScaffold\` + \`FHeader.nested\`) on all 9 pushed sub-screens (\`BackupRestoreView\`, \`CacheManagementView\`, \`PrivacyDashboardView\`, \`DuplicateReviewView\`, \`FixTagsReviewView\`, \`SmartPlaylistsView\`, \`ListeningRewindView\`, \`LogsView\`, \`PlaylistView\`)
- Copy-to-clipboard support on the global error popup, every log entry, log detail dialog, and **Copy all** in Activity Logs
- Desktop music folder management (\`LibraryFoldersDialog\` with native OS folder picker, \`library_folders.json\` persistence, and OS Music directory auto-detection via \`XDG_MUSIC_DIR\` / \`$HOME/Music\` / \`%USERPROFILE%\\Music\`)
- Widescreen desktop Now Playing concert stage with pinned full-width transport bar, and responsive 1/2/3-column grids in \`PluginsView\` and \`RadioScreen\`
- Automatic public Piped mirror failover in \`YtMusicPlugin\`

### Changed
- Prioritized \`YtMusicPlugin\` as the default online streaming and trending source; disabled \`AudiusPlugin\` by default
- Mobile landscape (\`compactLandscape\`) dual-deck Now Playing console, 64dp navigation rail, and single-column grids on \`PluginsView\` and \`RadioScreen\`

### Fixed
- Windows \`SMTCWindows.initialize()\` startup crash (\`Bad state: flutter_rust_bridge has not been initialized\`)
- Desktop \`Spacebar\` input being intercepted inside \`SearchView\` and other text fields
- Missing \`TalkerData.error\` details in Activity Logs
- \`PluginsView\` layout overflow inside desktop shell panes and at \`320dp\` width
- Windows Inno Setup (\`tool/build_installer.dart\` + \`.github/workflows/ci.yml\`) executable packaging and \`v*\` tag release upload

### Release Baseline (carried from Unreleased)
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
