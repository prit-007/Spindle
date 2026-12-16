# Agent Log — Full Improvement Pass

## Phase A — Information Architecture & Navigation (Tasks A1–A4)

- **Status**: Complete
- **Changes**:
  - **A1**: Reduced compact `FBottomNavigationBar` to 4 primary tabs (`Home`, `Library`, `Search`, `Settings`), added `Open Radio` and `Open Plugins` actions to `CommandPaletteDialog`, added `Stations` scope to `SearchView` (hiding album/artist grouping in Stations scope), and added a `Live Radio & Stations` entry in `HomeView`. Made `RadioScreen._ScanControls` responsive on compact widths (`< 460px` stacks Genre/Country vertically, ellipsizes header).
  - **A2**: Added collapsible `SOURCES` (`Plugins`) and `STATIONS` (`Radio`) groups to desktop `FSidebar`, with explicit `FocusNode`s and `CallbackShortcuts` (`arrowDown`/`arrowUp`) + `OrderedTraversalPolicy` for keyboard navigation.
  - **A3**: Created `AboutView` (`packages/app_ui/lib/src/screens/about_view.dart`) with version, `libmpv` LGPL-3.0+ license notice, `Export Diagnostics`, and `View logs` (`/logs` route). Moved `Activity Logs` out of `SettingsView` into `Settings -> About`.
  - **A4**: Verified per-tab `IndexedStack` + `TickerMode` scroll preservation across `LibraryView -> SearchView -> LibraryView`.
- **Verification**:
  - `./.agents/skills/tdd-guardrail-enforcer/scripts/verify_all.sh` passed (exit code 0):
    - `core_domain` purity & `app_ui` isolation: OK
    - Rust `cargo clippy` + tests: `audio_indexer` (11 passed), `mornye_js` (9 unit + 6 integration passed)
    - Drift codegen freshness: OK
    - `dart/flutter analyze` across all 7 packages (`app_ui`, `audio_engine`, `core_data`, `core_domain`, `local_ai`, `plugin_host`, `player_app`): 0 issues
    - `phase_a_navigation_test.dart`: 6 passed
    - Full Dart/Flutter test suites across all packages: all passed

## Phase B — Surface Ownership & Lightweight Up Next Sheet (Tasks B1–B2)

- **Status**: Complete
- **Changes**:
  - **B1**: Created [docs/ui_surfaces.md](file:///home/prit_vasani/projects/musicplayer/docs/ui_surfaces.md) defining single canonical owners per form factor (`<840dp` Mobile vs `≥840dp` Desktop). Extracted `SignalPathPanel` (`packages/app_ui/lib/src/widgets/signal_path_panel.dart`) shared between Now Playing's X-Ray sheet and `DesktopInspector`'s `Info` tab. Updated `DesktopInspector` (`packages/app_ui/lib/src/widgets/desktop_inspector.dart`) with 3 interactive tabs (`Lyrics`, `Up Next`, `Info`) reusing `LyricsView`, `UpNextQueueBody`, and `SignalPathPanel`. Updated `AdaptiveShell` (`_isLargeScreen` `≥840dp`) so desktop MiniPlayer Up Next switches the Inspector instead of opening a separate modal sheet.
  - **B2**: Added `showQuickUpNextSheet` (`packages/app_ui/lib/src/widgets/up_next_queue_sheet.dart`) for Mobile `<840dp` MiniPlayer (`mini_player_up_next_btn`), capped at the next 10 upcoming tracks with reorder handles and an `"Open full queue"` action that opens `NowPlayingView` directly on the Queue sheet (`openQueueOnInit: true`), with zero duplicated full-queue controls.
- **Verification**:
  - `phase_b_surface_ownership_test.dart`: 2 passed
  - `./.agents/skills/tdd-guardrail-enforcer/scripts/verify_all.sh` passed (exit code 0).

## Phase C — Playback Correctness & Honesty (Tasks C1–C6)

- **Status**: Complete
- **Changes**:
  - **C1**: Updated `MpvAudioEngine._crossfadeToStandby()` to ramp over `_crossfadeDuration` instead of a hardcoded 400ms constant; verified zero-fade `skipToNext()` when `crossfade == Duration.zero` (default per D-1). Updated `SettingsView` to show `Gapless playback` when zero-fade is active and `Crossfade (Ns)` otherwise.
  - **C2**: Added `isBitPerfectSupported` / `setBitPerfectSupported` to `PlayerController`; disabled EQ, loudness normalization, limiter, silence trimmer, and playback speed in `SettingsView` with `"Bit-perfect is on, so processing is bypassed."`, disabled bit-perfect toggle with `"This output doesn't support bit-perfect."` when unsupported, and updated `SignalPathPanel` to show `"Bypassed"` for GAIN/EQ/LIMITER when bit-perfect is active.
  - **C3**: Simplified ReplayGain in `SettingsView` to a two-option control (`Normal` / `Consistent loudness`) with an `Advanced` toggle revealing all four modes (`off`, `track`, `album`, `smart`).
  - **C4**: Added `pendingCount()` to `DriftScrobbleRepository`, scrobble status properties on `PlayerController`, and `Accounts & Scrobbling` (`pending_scrobbles_tile`) in `SettingsView` showing pending count, last submission time, and the 4-minute / 50% qualification rule.
  - **C5**: Added `recoveryToastListenable` + `reportRecovery` on `PlayerController` and wired `FToaster` + `showFToast` (4s auto-dismiss, deduplicated per recovery, suppressed for `retrySameSource`) in `AdaptiveShell`.
  - **C6**: Removed the 5-second periodic checkpoint `Timer` from `PlaybackCoordinator` so checkpoints persist only on track change, pause/completion/error, seek completion, queue mutation, and app backgrounding/dispose.
- **Verification**:
  - `mpv_audio_engine_test.dart`: 20 passed (2 new C1 unit tests)
  - `playback_coordinator_test.dart`: 27 passed (new C6 10-minute playback no-periodic-writes test)
  - `scrobble_repository_test.dart`: 1 passed (new C4 qualification boundary test)
  - `phase_c_playback_honesty_test.dart`: 3 passed (new C1/C2/C3/C4/C5 widget tests)
  - `./.agents/skills/tdd-guardrail-enforcer/scripts/verify_all.sh` passed (exit code 0).

## Phase D — Plugin Trust & Plain Language (Tasks D1–D4)

- **Status**: Complete
- **Changes**:
  - **D1**: Created `packages/app_ui/lib/src/plugins/capability_labels.dart` (`capabilityLabel`) mapping all `PluginCapability` enum values to plain-language labels (`Plays tracks`, `Shows charts`, `Provides lyrics`, etc.); wired into `PluginsView` and `SettingsView`.
  - **D2**: Updated `PluginsView._showAllowlistDialog` to display `"This plugin can connect to: ..."` and optional repository/source URL, block wildcard/empty domains with `"Wildcard domains are rejected for security."`, and require an explicit `"Install"` tap.
  - **D3**: Renamed `Smart Replace` UI labels in `SettingsView` and `PluginsView` to `"Automatic fallback"` with help text `"If a source fails, try the next one in your priority order."`.
  - **D4**: Added `failureCategoryLabel` and `pluginHealthLabel` in `capability_labels.dart` (`Working`, `Some failures`, `Failing` + plain error categories) and wired into `PluginsView`.
- **Verification**:
  - `phase_d_plugin_trust_test.dart`: 3 passed (2 unit + 1 widget)
  - `./.agents/skills/tdd-guardrail-enforcer/scripts/verify_all.sh` passed (exit code 0).

## Phase E — Home Redesign (Tasks E1–E5)

- **Status**: Complete
- **Changes**:
  - **E1**: Updated `LayoutConfig.defaults()` to 4 visible Home sections (`jump_back_in`, `quick_picks`, `on_rotation`, `sonic_mixes`) while preserving saved user configs on load and showing a one-time migration notice when `ai_picks` was previously visible. Created `ForYouView` (`packages/app_ui/lib/src/screens/for_you_view.dart`) for AI Picks & Auto-Suggested Online, reachable from Home's header (`home_for_you_btn`).
  - **E2**: Added pure-Dart `HomeShelfReasons` (`packages/core_domain/lib/src/models/home_shelf_reasons.dart`) for Jump Back In, Quick Picks, Sonic Mixes, and 7-day-windowed `For You` artist play counts with generic fallback.
  - **E3**: Separated `HomeView` filter strip into `Mood` (`home_mood_row`) and `Show` (`home_show_filter_row`, `HomeShowFilter`) so only `Show` reshapes shelves.
  - **E4**: Added `InteractionType.dislike` (`-2.0`), `RadioRecommender.recommend(..., excludedTrackIds: ...)`, `PlayerController.dontRecommendTrack` / `undoDontRecommend`, `"Don't recommend"` in `TrackActionSheet` and `NowPlayingView` Tools sheet, and a 4s `FToast` Undo action in `AdaptiveShell`.
  - **E5**: Added `home_small_library_card` empty state when `< 20` tracks are in the library.
- **Verification**:
  - `phase_e_home_domain_test.dart`: 4 passed (unit)
  - `phase_e_home_redesign_test.dart`: 3 passed (widget)
  - `./.agents/skills/tdd-guardrail-enforcer/scripts/verify_all.sh` passed (exit code 0).

## Phase F — Library & Playback Mode Polish

- **Status**: Complete
- **Changes**:
  - **C1 Polish (`SettingsView`)**: Added explicit `Gapless` (`playback_mode_gapless`) and `Crossfade` (`playback_mode_crossfade`) mode selector buttons above the crossfade duration pills.
  - **F1 (`LibraryView`)**: Added active filter chips strip (`library_active_filter_chips`) with per-filter dismiss and `Clear all` (`chip_clear_all_filters`) when 2+ filters are active.
  - **F2 (`LibraryView`)**: Added filtered empty state (`library_filter_empty_state`) with `"No tracks match these filters"` and `Clear filters` button (`library_clear_filters_btn`), keeping the active filter chips strip visible above.
  - **F3 (`LibraryView` / `SettingsView`)**: Removed `library_edit_layout_btn` from `LibraryView` and added `'Home and Library layout'` tiles (`settings_home_layout_tile`, `settings_library_layout_tile`) in `SettingsView`.
  - **F4 (`core_domain` / `core_data` / `LibraryView`)**: Added `computeTrackSortKey` in `packages/core_domain/lib/src/models/sort_key.dart` (Latin fold, Devanagari, Gujarati, `#`), added `Tracks.sortKey` column (`schemaVersion => 11`) with migration in `AppDatabase`, and wired `AlphabetScrubRail` / section grouping to `computeTrackSortKey`.
  - **F5 (`AdaptiveShell` / `WaveformSeekbar` / `docs/keyboard.md`)**: Changed global shell seek shortcuts to `Shift+ArrowLeft` / `Shift+ArrowRight`, added focused `ArrowLeft` / `ArrowRight` seek handling to `WaveformSeekbar`, and documented shortcuts in `docs/keyboard.md`.
- **Verification**:
  - `phase_f_sort_key_test.dart`: 4 passed (unit)
  - `migration_v10_to_v11_test.dart`: 1 passed (Drift schema/sortKey)
  - `phase_f_library_test.dart`: 3 passed (widget)
  - `./.agents/skills/tdd-guardrail-enforcer/scripts/verify_all.sh` passed (exit code 0: Rust 26 passed, `app_ui` 295, `audio_engine` 50, `core_data` 80, `core_domain` 123, `local_ai` 3, `plugin_host` 39, `player_app` 1).

## Phase G — Now Playing (Tasks G1–G6)

- **Status**: Complete
- **Changes**:
  - **G1 (`NowPlayingView`)**: Converted mobile Lyrics toggle (`open_lyrics_sheet`) to an inline panel with compact header + `close_bottom_sheet` above the fixed `WaveformSeekbar` and transport controls, and wrapped `_lyricsPanel` action button text in `Flexible` so 360dp @ 200% text scale never overflows.
  - **G2 (`NowPlayingView`)**: Added `SignalPathPanel` inside the `Info` tab of `_lyricsAndQueueTabs`, keeping `SignalPathGraph` absent from the main Now Playing body.
  - **G3 (`PlayerController` / `LyricsView` / `DesktopInspector`)**: Replaced the cycling display-mode button with a segmented control (`lyrics_display_mode_segmented`: `Original` / `Romanized` / `Translated`) showing only options with data and hidden when only original exists; moved `lyricsDisplayMode` onto `PlayerController` so it persists globally without resetting playback position.
  - **G4 (`NowPlayingPalette` / `LyricsView`)**: Added `contrastRatio`, `effectiveBackdrop`, and `inactiveLyricColor` on `NowPlayingPalette` guaranteeing >= 4.5:1 WCAG contrast for inactive lyric lines without blurring text.
  - **G5 (`LyricsView`)**: Verified visible `Sync` button (`lyrics_sync_toggle`) opening the offset nudge/reset bar.
  - **G6 (`PlayerController` / `SettingsView` / `NowPlayingView`)**: Added `isLowEndDevice` defaults and independent `animatedBackgroundEnabled`, `spectrumEnabled`, and `breathingArtworkEnabled` flags on `PlayerController`, wired to 3 switches in `SettingsView` and gating `AmbientBackdrop`, `SpectrumVisualizer`, and breathing artwork in `NowPlayingView`.
- **Verification**:
  - `phase_g_now_playing_test.dart`: 5 passed (unit + widget)
  - `./.agents/skills/tdd-guardrail-enforcer/scripts/verify_all.sh` passed (exit code 0: Rust 26 passed, `app_ui` 300, `audio_engine` 50, `core_data` 80, `core_domain` 123, `local_ai` 3, `plugin_host` 39, `player_app` 1).

## Phase H — Feedback, Errors, Undo & Confirmation (Tasks H1–H4)

- **Status**: Complete
- **Changes**:
  - **H1 (`UndoController` / `PlayerController`)**: Created `UndoController` (`packages/app_ui/lib/src/undo/undo_controller.dart`) with a 4-second expiry window, replacement semantics, and injectable clock; wired into `PlayerController` for queue removal, playlist deletion, and `"Don't recommend"`.
  - **H2 (`CacheManagementView` / `BackupRestoreView`)**: Added `showFDialog` confirmation dialogs for Clean Orphaned Files, Clear Artwork Cache, Clear Lyrics Cache, and Import Backup (overwrite).
  - **H3 (`ErrorCopy` / `docs/error_copy.md`)**: Created `ErrorCopy` (`packages/core_domain/lib/src/errors/error_copy.dart`) with 3-part `UserFacingError` copy for every `FailureCategory` (no raw exception text) and documented it in [docs/error_copy.md](file:///home/prit_vasani/projects/musicplayer/docs/error_copy.md).
  - **H4 (`HomeView` / `LibraryView` / `CacheManagementView`)**: Added `"Offline. Showing local music."` banner (`offline_local_only_banner`) when offline with online sources enabled, plus low-storage (`< 1 GB`, `low_storage_warning`) and cache-limit (`cache_limit_warning`) warnings in `CacheManagementView`.
- **Verification**:
  - `phase_h_error_copy_test.dart`: 2 passed (unit)
  - `phase_h_feedback_test.dart`: 5 passed (unit + widget)
  - `./.agents/skills/tdd-guardrail-enforcer/scripts/verify_all.sh` passed (exit code 0: Rust 26 passed, `app_ui` 305, `audio_engine` 50, `core_data` 80, `core_domain` 125, `local_ai` 3, `plugin_host` 39, `player_app` 1).

## Phase I — First Run & Onboarding (Tasks I1–I3)

- **Status**: Complete
- **Changes**:
  - **I1 & I2 (`OnboardingView`)**: Created `OnboardingView` (`packages/app_ui/lib/src/screens/onboarding_view.dart`) with 3 steps (Welcome -> Music Folders / Storage Permission with `Skip for now` -> Start Listening), plus non-looping `denied` / `permanentlyDenied` reason banner and `Open System Settings` action.
  - **I3 (`LibraryView`)**: Added `Choose Music Folders` (`library_empty_folders_btn`) and `Open Sources` (`library_empty_sources_btn`) actions to the empty-library card.
- **Verification**:
  - `phase_i_j_onboarding_settings_test.dart` (I1–I3): 3 passed (widget)

## Phase J — Settings IA & Privacy Dashboard (Tasks J1–J2)

- **Status**: Complete
- **Changes**:
  - **J1 (`SettingsView`)**: Verified top search field (`settings_search_field`) filters settings groups and labels (e.g., `"gapless"`).
  - **J2 (`PrivacyDashboardView` / `PlayerController` / `SettingsView`)**: Created `PrivacyDashboardView` (`packages/app_ui/lib/src/screens/privacy_dashboard_view.dart`) listing active network features (`onlineArtworkConsent`, `scrobblingEnabled`, `onlineLyricsConsent`, enabled plugins) and what data each sends, with a one-tap `"Turn off all network features"` (`privacy_turn_off_all_btn`) action; linked from `SettingsView` (`settings_privacy_dashboard_tile`).
- **Verification**:
  - `phase_i_j_onboarding_settings_test.dart` (J1–J2): 2 passed (widget)
  - `./.agents/skills/tdd-guardrail-enforcer/scripts/verify_all.sh` passed (exit code 0: Rust 26 passed, `app_ui` 310, `audio_engine` 50, `core_data` 80, `core_domain` 125, `local_ai` 3, `plugin_host` 39, `player_app` 1).

## Phase K — Accessibility & Localization (Tasks K1–K5)

- **Status**: Complete
- **Changes**:
  - **K1 (`WaveformSeekbar` / `EqPanel` / `LyricsView` / `AudioEqualizerBars` / `SpectrumVisualizer`)**: Updated `WaveformSeekbar` semantics (`"Playback position"`, `"{mm:ss} of {mm:ss}"`, 5-second steps), `EqPanel` band slider semantics (`"{freq} Hz gain"`, `"{gain} dB"`, 0.5 dB steps), `LyricsView` active-line `SemanticsService.sendAnnouncement`, and wrapped `AudioEqualizerBars` and `SpectrumVisualizer` in `ExcludeSemantics`.
  - **K2**: Verified primary Now Playing play/pause touch target >= 48×48dp.
  - **K4 (`PlayerController` / `SettingsView` / `MusicPlayerApp`)**: Added `reduceMotion` setting (`motion_reduce_motion_switch`) propagating into `MediaQuery.disableAnimations` and disabling animated background, spectrum, and breathing artwork.
  - **K5 (`l10n`)**: Added `packages/app_ui/l10n.yaml` and `app_en.arb`, `app_hi.arb`, `app_gu.arb` (machine-assisted placeholders marked `TODO(review)`) and verified RTL rendering in `LibraryView`.
- **Verification**:
  - `phase_k_accessibility_test.dart`: 4 passed (widget)
  - `./.agents/skills/tdd-guardrail-enforcer/scripts/verify_all.sh` passed (exit code 0: Rust 26 passed, `app_ui` 314, `audio_engine` 50, `core_data` 80, `core_domain` 125, `local_ai` 3, `plugin_host` 39, `player_app` 1).

## Phase L — Data, Search, Storage & Security (Tasks L1–L6)

- **Status**: Complete
- **Changes**:
  - **L1 (`core_data`)**: Kept compact `tracks_fts` (`unicode61`) + `LIKE` fallback for Indic/CJK substring search (dropping `tracks_fts_trigram` in `schemaVersion => 14` per owner preference for smaller DB size: `3,678,208 B` vs `7,065,600 B` on 20k tracks).
  - **L2 (`core_data`)**: Created `DuplicateDetector` (`packages/core_data/lib/src/duplicate_detector.dart`) grouping by `(byteSize, durationBucket50ms, partialHash)` and confirming via full-file SHA-256 without ever deleting files.
  - **L3 (`core_domain` / `core_data`)**: Added `BackupMetadata.checksum`, gzipped `.mplaybackup` export excluding `lyrics_cache`, SHA-256 checksum verification + atomic `_db.transaction` on import, and sibling `.m3u8` playlist export.
  - **L4 (`core_data`)**: Added `SecureKeyValueStorage` + `SecureCredentialStore` with `migrateFromFile` from legacy `FileCredentialStore`.
  - **L5 (`core_data`)**: Added `StorageBudgetEnforcer` (`defaultLimitBytes = 2 GB`) for LRU cache eviction that never deletes library files.
  - **L6 (`verify_all.sh`)**: Added `app_ui material_ui allowlist check` to `verify_all.sh`.
- **Verification**:
  - `phase_l_data_security_test.dart` + `schema_test.dart`: 10 passed
  - 20k-track FTS5 benchmark: Latin prefix search (`"midn"`) completed in `8.71 ms` (`8708 us`, `< 10 ms` target); DB size `3,678,208 B` without `tracks_fts_trigram` vs `7,065,600 B` with `tracks_fts_trigram` (`+92.1%`, exceeds 30% threshold — flagged for owner decision).
  - `./.agents/skills/tdd-guardrail-enforcer/scripts/verify_all.sh` passed (exit code 0: Rust 26 passed, `app_ui` 314, `audio_engine` 50, `core_data` 85, `core_domain` 125, `local_ai` 3, `plugin_host` 39, `player_app` 1).

## Phase M — New Features (Tasks M1–M9)

- **Status**: Complete
- **Changes**:
  - **M1 (`SmartPlaylist` / `DriftSmartPlaylistRepository` / `SmartPlaylistsView`)**: Added 7 rule types (`addedWithinDays`, `formatEquals`, `losslessOnly`, `notPlayedWithinDays`, `mostSkipped`, `genreEquals`, `artistEquals`) combined with AND, `smart_playlists` Drift table (`schemaVersion => 13`), and `SmartPlaylistsView` with `"Edit rules"` empty state.
  - **M2 (`TagProposalGenerator` / `FixTagsReviewView`)**: Added non-destructive tag cleanup proposal generator and review screen (`Accept`, `Reject`, `Accept all`) updating library records only without touching files on disk.
  - **M3 (`DuplicateReviewView`)**: Added duplicate review screen with `"Keep this one"` (library-only hiding) and `"Open in folder"`, with zero file-deletion actions.
  - **M4 (`AndroidAutoBrowseTree` / `docs/android_auto.md`)**: Documented Android Auto requirements and built pure-Dart 6-category browse tree (`depth <= 3`).
  - **M5 (`HomeWidgetSnapshot`)**: Added pure-Dart `HomeWidgetSnapshot.fromPlayback` state builder (no network calls).
  - **M6 (`DspProfileResolver` / `EqPanel`)**: Added `album -> device -> global` resolver and `activeProfileSourceLabel` badge in `EqPanel`.
  - **M7 (`CommandPaletteDialog`)**: Added empty-query recents, `"> "` commands-only routing, and `"@"` artist/album routing.
  - **M8 (`ListeningStatsCsvExporter` / `ListeningStatsShareDialog`)**: Added RFC-4180 CSV export (`month,play_count,listening_minutes`) + `Export CSV` action.
  - **M9 (`TrackActionSheet` / `MiniPlayer`)**: Added `"Sleep timer"` action and MiniPlayer long-press Sleep timer picker including `"End of track"`.
- **Verification**:
  - `phase_m_domain_test.dart`: 6 passed (unit)
  - `phase_m_features_test.dart`: 6 passed (widget)
  - `./.agents/skills/tdd-guardrail-enforcer/scripts/verify_all.sh` passed (exit code 0: Rust 26 passed, `app_ui` 320, `audio_engine` 50, `core_data` 85, `core_domain` 131, `local_ai` 3, `plugin_host` 39, `player_app` 1).

## Phase N — Quality Gates & Device Validation (Tasks N1–N5)

- **Status**: Complete (headless Linux CI verified; physical Redmi 9 manual checks logged as pending attached device)
- **Changes**:
  - **N1**: Added `phase_n_golden_matrix_test.dart` covering 360dp portrait, 1280dp split-pane, 200% text scale, Gujarati text, and reduce-motion with baseline goldens in `packages/app_ui/test/goldens/`.
  - **N2**: Added `phase_n_frame_budget_test.dart` scrolling a 463-track `LibraryView` and expanding `NowPlayingView`.
  - **N3**: Added `phase_n_crash_recovery_test.dart` verifying queue/track checkpoint restore with playback parked (`!playing`).
  - **N4**: Added explicit `Accessibility gate (K1-K5)` step to `verify_all.sh`.
  - **N5**: Created internal [docs/device_validation_log.md](file:///home/prit_vasani/projects/musicplayer/docs/device_validation_log.md).
