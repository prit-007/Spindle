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
