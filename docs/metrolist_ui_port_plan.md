# Metrolist UI Port Plan — Flutter / forui

**Source:** `https://github.com/MetrolistGroup/Metrolist.git` (cloned to `/tmp/opencode/Metrolist`)
**Target:** `packages/app_ui` (Flutter 3.50.2 / Dart 3.14.2, `forui` 0.28.1 shell + bespoke `CustomPainter` media widgets)
**Status:** Planning — not yet implemented
**License note:** Metrolist is GPL-3.0. We study UX/structure only; we do **not** copy Kotlin source verbatim. All Flutter/Dart code is written fresh under our own licensing, consistent with AGENTS.md.

---

## 1. What Metrolist's UI Contains (inventory)

Metrolist is Compose Multiplatform (Kotlin): desktop (JVM + Skia), Android, iOS. The UI layer lives in:
- `desktopApp/src/jvmMain/kotlin/com/metrolist/desktop/ui/` — desktop screens, components, theme, layouts
- `shared/src/commonMain/kotlin/com/metrolist/shared/ui/` — shared theme, navigation, icons, haptics
- `shared/src/desktopMain/kotlin/com/metrolist/shared/ui/` — desktop-specific UI
- `shared/src/androidMain/kotlin/com/metrolist/shared/ui/` — Android-specific UI

### Navigation & shell
| Metrolist concept | File | Flutter/forui equivalent |
|---|---|---|
| `AdaptiveNavigationScaffold` / `NavigationSuiteScaffold` | `shared/ui/navigation/AdaptiveNavigationScaffold.kt` | `AdaptiveShell` (already exists) + `FSidebar` / `FBottomNavigationBar` |
| `NavigationSuiteType` → rail (desktop) vs bottom bar (compact) | `AdaptiveNavigationScaffold.kt` | `consoleLayoutClassFor(size)` + `size.width` breakpoints |
| `AdaptiveWidthBreakpoint` COMPACT/MEDIUM/EXPANDED/LARGE | `AdaptiveNavigationScaffold.kt` | `WindowSizeClass` mapping: compact <600, medium 600–840, expanded 840–1200, large >1200 |
| `ExpressLayout` / `FocusedLayout` / `AdaptiveDesktopLayout` | `desktop/ui/layouts/AppLayouts.kt` | `AdaptiveShell.build` with `_desktopContent` inspector + `content` Stack |
| `CustomTitleBar` / `TopBarWithPlayer` | `desktop/ui/components/` | `_ImmersiveTopHeader` + `FScaffold.header` (already exists) |
| `StandardBottomPlayer` | `desktop/ui/components/` | `MiniPlayer` (already exists) + bottom player bar |
| Sidebar edit / reorder / toggle visibility | `AppLayouts.kt` `DesktopNavigationScaffold` | Future: reorderable `FSidebarItem` list + persistence via controller |

### Player surfaces
| Metrolist concept | File | Flutter/forui equivalent |
|---|---|---|
| `Miniplayer` (floating bottom, drag to expand) | `desktop/ui/components/Miniplayer.kt` | `lib/src/widgets/mini_player.dart` + floating overlay in shell |
| `FullscreenPlayer` | `desktop/ui/components/FullscreenPlayer.kt` | `NowPlayingView` via `SectionMorphRoute` (already exists) |
| `PlayerContentComponents` / `TrackComponents` | `desktop/ui/components/` | `now_playing_view.dart`, `track_artwork.dart`, `karaoke_lyric_line.dart`, `waveform_seekbar.dart` |
| `DesktopQueueContent` / `DesktopLyricsContent` (resizable side panes) | `desktop/ui/components/` | `DesktopInspector` (lyrics + queue tabs, already exists) + `UpNextQueueSheet` |
| `PersistentPlayerDrawer` / `LyricsDrawer` | `desktop/ui/components/` | Inspector panel + sheets (already exists) |
| `QueueSideSheet` / `LyricsSideSheet` | `desktop/ui/components/` | `UpNextQueueSheet` / lyrics sheet (already exists) |
| `ActiveLyricsLine` / karaoke word sync | `desktop/ui/components/ActiveLyricsLine.kt` | `karaoke_lyric_line.dart` + `lyrics_view.dart` (already exists) |

### Screens
| Metrolist screen | File | Flutter/forui equivalent |
|---|---|---|
| Home | `desktop/ui/screens/HomeScreen.kt` | `home_view.dart` |
| Browse / featured | `desktop/ui/screens/BrowseScreen.kt` | `for_you_view.dart` / `home_view.dart` |
| Search | `desktop/ui/screens/SearchResultsList.kt` | `search_view.dart` |
| Library | `desktop/ui/screens/LibraryScreen.kt` | `library_view.dart` |
| Album | `desktop/ui/screens/AlbumScreen.kt` | `album_view.dart` |
| Artist | `desktop/ui/screens/ArtistScreenHost.kt` | `artist_view.dart` |
| Playlist (local + remote) | `desktop/ui/screens/LocalPlaylistScreen.kt`, `PlaylistScreen.kt` | `playlist_view.dart` |
| Podcast | `desktop/ui/screens/PodcastScreen.kt` | (future) |
| History | `desktop/ui/screens/HistoryScreen.kt` | (future) |
| Statistics | `desktop/ui/screens/StatsScreen.kt` | `listening_charts_view.dart`, `listening_recap_view.dart` |
| Radio | `desktop/ui/screens/RadioScreen.kt` | `radio_screen.dart` |
| Settings (+ subpages) | `desktop/ui/screens/settings/` | `settings_view.dart` + `settings_subpages.dart` |
| Plugins | `desktop/ui/screens/PluginsView.kt` | `plugins_view.dart` |
| Onboarding | `desktop/ui/screens/DesktopOnboarding.kt` | `onboarding_view.dart` |

### Theme & motion
| Metrolist concept | File | Flutter/forui equivalent |
|---|---|---|
| `MetrolistTheme` (seed color, pure black, Matugen palette, expressive motion) | `desktop/ui/theme/Theme.kt` + `shared/ui/theme/DesktopTheme.kt` | `studio_dark_theme.dart` + `now_playing_palette.dart` (already exists) |
| `MetrolistTypography` (locale-aware system fonts) | `shared/ui/theme/` | `FThemeData.typography` via `buildStudioDarkTheme(touch:)` (already exists) |
| Artwork-derived seed color extraction (Skia) | `DesktopTheme.kt` `ThemeColorExtractor` | `artwork_palette.dart` + `material_color_utilities` (already exists) |
| Springs (`Spring.DampingRatioNoBouncy`, `StiffnessMediumLow`) for drawer open/close | `AppLayouts.kt` `AnimatedVisibility` | `AnimatedContainer` / `AnimatedSize` with `Curves.easeInOutCubic` + spring-ish curves; `SectionMorphRoute` |

---

## 2. Device Form-Factor Strategy

Following AGENTS.md ADR-0001 and the existing `WindowSizeClass` mapping (compact <600, medium 600–840, expanded 840–1200, large >1200):

| Form factor | Width | Navigation | Player surface | Layout pattern |
|---|---|---|---|---|
| **Mobile (compact)** | < 600dp | `FBottomNavigationBar` (4 tabs) | Floating `MiniPlayer` at bottom; tap → `NowPlayingView` full-screen route | Single column, immersive header on sub-views |
| **Tablet (medium)** | 600–840dp | `FBottomNavigationBar` or compact rail | Bottom player bar + optional side sheet (queue/lyrics) | Single column with bottom nav; side sheets on demand |
| **Desktop (expanded)** | 840–1200dp | `FSidebar` rail | Bottom player bar + right inspector panel (≥1200) or side sheets | Sidebar + content; inspector optional |
| **Desktop (large)** | ≥ 1200dp | `FSidebar` rail (expanded) | Resizable queue + lyrics panes beside content (Metrolist "canShowBoth") | Sidebar + content + inspector (lyrics + queue tabs) |

The existing `AdaptiveShell` already implements most of this (`_desktopContent`, `_compactLandscapeRail`, `FScaffold.sidebar`/`footer`). The port adds **Metrolist-specific screens/components** inside that shell and matches Metrolist's breakpoint behavior.

---

## 3. Theme & Color System Port

Metrolist derives its palette from artwork (Matugen) with a seed color, pure-black option, and Material3 Expressive motion. Your app already has a close analogue:

- `studio_dark_theme.dart` — `buildStudioDarkTheme(touch, preset, customAccent)` with `PlayerThemePreset.metrolist` (sky `#38BDF8`) and `walkmanRetro` (amber `#F59E0B`).
- `now_playing_palette.dart` — artwork tint clamping, WCAG contrast, `inactiveLyricColor`.
- `artwork_palette.dart` — per-album color extraction cached via `material_color_utilities`.

**Plan:** Keep `buildStudioDarkTheme` as the single theme source (one design system per AGENTS.md). Add a `metrolist` preset toggle that:
1. Defaults accent to Metrolist sky `#38BDF8` (already present).
2. Uses `FTheme.neutral.dark` `.desktop` / `.touch` variants (already present).
3. Applies tabular figures, disciplined border radius ladder (already present).
4. Optionally derives seed from current artwork (wire `activeAccentColor` → `NowPlayingPalette.resolveTint`, already wired in `AdaptiveShell` ambient wash).

No second UI kit. No `mix`/`shadcn`/`fluent_ui`.

---

## 4. Navigation & Shell Port Details

The Kotlin `AdaptiveNavigationScaffold` uses `NavigationSuiteScaffold` which auto-selects rail vs bottom bar by window size class. Flutter has no direct equivalent; `AdaptiveShell` already hand-rolls this with three branches:

1. `compact` (<840, not compact landscape) → `FScaffold` with `FBottomNavigationBar`.
2. `compactLandscape` → `FScaffold` with 64px rail (`_compactLandscapeRail`).
3. default (≥840) → `FScaffold` with `FSidebar` + optional `DesktopInspector` (≥1200).

**Metrolist additions to carry over:**

| Feature | Kotlin | Flutter implementation |
|---|---|---|
| Top bar with inline search + player controls | `TopBarWithPlayer` | `_ImmersiveTopHeader` + `FScaffold.header` suffixes/prefixes (already present) |
| Back / forward buttons in header | `CustomTitleBar` / `TopBarWithPlayer` | Already present (`_canGoBack`/`_canGoForward`, mouse back/forward) |
| Ctrl+K command palette, Ctrl+I inspector, Alt+←/→ | `_handleGlobalKey` | Already present |
| Sidebar "SOURCES"/"STATIONS"/"PINNED" groups | `FSidebar` children | Already present |
| Sidebar reorder / edit / toggle visibility | `LibraryState.isEditingSidebar`, `onReorderFinished` | Future phase: add `EditableSidebar` controller state + persist order |
| Window drag title bar (desktop) | `WindowDraggableArea` | Flutter desktop window decorations are OS-managed; skip (or add drag-handle zone in header) |

---

## 5. Screen-by-Screen Port Matrix

Each Metrolist screen becomes a Flutter widget in `lib/src/screens/` receiving `PlayerController` (the single source of truth per AGENTS.md). No screen talks to `core_data`/`audio_engine` directly.

| # | Metrolist screen (Kotlin) | Target Flutter widget | Notes |
|---|---|---|---|
| 1 | `HomeScreen` | `home_view.dart` | Already exists; align hero/sections with Metrolist home |
| 2 | `BrowseScreen` | `for_you_view.dart` / `home_view.dart` | Editorial hero carousel already exists (`editorial_hero_carousel.dart`) |
| 3 | `SearchResultsList` | `search_view.dart` | Already exists |
| 4 | `LibraryScreen` | `library_view.dart` | Already exists |
| 5 | `AlbumScreen` | `album_view.dart` | Already exists |
| 6 | `ArtistScreenHost` / `AboutArtistScreenHost` | `artist_view.dart` | Already exists |
| 7 | `LocalPlaylistScreen` / `PlaylistScreen` | `playlist_view.dart` | Already exists |
| 8 | `PodcastScreen` | `podcast_view.dart` (new) | Not yet in your app — add |
| 9 | `HistoryScreen` | `history_view.dart` (new) | Not yet — add |
| 10 | `StatsScreen` | `listening_charts_view.dart` + `listening_recap_view.dart` | Already exist |
| 11 | `RadioScreen` | `radio_screen.dart` | Already exists |
| 12 | `Settings` + subpages | `settings_view.dart` + `settings_subpages.dart` | Already exist; add desktop-specific subpages (storage, backup, about, devtools) |
| 13 | `DesktopOnboarding` | `onboarding_view.dart` | Already exists |
| 14 | `LastFmArtistBrowser` | (future) | Last.fm integration — defer |
| 15 | `ListenTogetherScreen` | (future) | Sync playback — defer |
| 16 | `StatisticsMatching` | (future) | Defer |

New screens to create: `podcast_view.dart`, `history_view.dart`.

---

## 6. Component Port Matrix (Kotlin Compose → Flutter)

| Metrolist component | File | Target | Status |
|---|---|---|---|
| `Miniplayer` | `Miniplayer.kt` | `mini_player.dart` | Exists — align drag-to-expand + playback state |
| `FullscreenPlayer` | `FullscreenPlayer.kt` | `NowPlayingView` + `SectionMorphRoute` | Exists |
| `PlayerContentComponents` | `PlayerComponents.kt` | `now_playing_view.dart`, `track_artwork.dart` | Partial |
| `TrackComponents` | `TrackComponents.kt` | `track_artwork.dart`, list tiles | Partial |
| `DesktopQueueContent` | `desktop/ui/components/` | `DesktopInspector` queue tab + `UpNextQueueSheet` | Exists |
| `DesktopLyricsContent` | `desktop/ui/components/` | `DesktopInspector` lyrics tab + lyrics sheet | Exists |
| `PersistentPlayerDrawer` | `desktop/ui/components/` | Inspector panel | Exists |
| `LyricsDrawer` | `desktop/ui/components/` | Inspector panel / sheet | Exists |
| `QueueSideSheet` | `QueueSideSheet.kt` | `UpNextQueueSheet` | Exists |
| `LyricsSideSheet` | `LyricsSideSheet.kt` | lyrics sheet | Exists |
| `AddToPlaylistDialog` | `AddToPlaylistDialog.kt` | track action sheet | `track_action_sheet.dart` exists |
| `AddSongDialog` | `AddSongDialog.kt` | dialog | Future |
| `SongSwipeActions` | `SongSwipeActions.kt` | list swipe actions | Future |
| `DeviceConnectSideSheet` | `DeviceConnectSideSheet.kt` | settings subpage | Future (device connect) |
| `DesktopCastDialog` | `DesktopCastDialog.kt` | cast dialog | Future |
| `TokenLoginDialog` / `LoginDialog` / `DiscordLoginDialog` | login dialogs | auth dialogs | Future |
| `AnimatedCover` | `AnimatedCover.kt` | `shared_artwork_hero.dart` / `track_artwork.dart` | Exists |
| `VideoRenderer` / `VideoMiniViewer` / `VideoFullscreenOverlay` | video components | (future) | Video — defer (libmpv focus) |
| `MetroEqProfilePicker` | `MetroEqProfilePicker.kt` | `eq_panel.dart` | Exists |
| `ItemContextMenu` | `ItemContextMenu.kt` | context menu | Future |
| `PlayerMenu` | `PlayerMenu.kt` | player menu | Future |
| `DesktopMenuBar` | `DesktopMenuBar.kt` | (skip — OS menus) | Skip |
| `ShortcutsOverlay` | `ShortcutsOverlay.kt` | keyboard shortcuts help | Future |
| `DesktopPlayerMotion` | `DesktopPlayerMotion.kt` | player enter/exit motion | `SectionMorphRoute` exists |

---

## 7. Animation & Motion Standards (60fps, "smoothness & finess")

Metrolist uses Compose springs (`Spring.DampingRatioNoBouncy`, `StiffnessMediumLow/Medium`) and `tween(200)`/`tween(150)` fades for drawer open/close, plus `expandHorizontally`/`shrinkHorizontally`. Flutter equivalents:

| Motion | Metrolist (Kotlin) | Flutter implementation |
|---|---|---|
| Drawer slide-in (queue/lyrics panes) | `expandHorizontally(spring)` + `fadeIn(tween 200)` | `AnimatedSize` + `AnimatedContainer` with `Curves.easeInOutCubic`, duration 200–300 ms |
| Now Playing enter/exit | `SectionMorphRoute` (Compose shared-axis) | `SectionMorphRoute` (already exists in your app) |
| Tab/content crossfade | `AnimatedContent` / `fadeIn`+`fadeOut` | `IndexedStack` + `TickerMode` (already in `AdaptiveShell`) |
| Mini player expand/collapse | `animateFloatAsState(spring)` | `AnimatedContainer` + `AnimatedCrossFade` |
| Hover/press states | `collectIsHoveredAsState` / `collectIsPressedAsState` | `StatefulWidget` hover listeners + `AnimatedContainer` |
| Ambient artwork wash | `AnimatedContainer` (500ms, `easeInOutCubic`) | Already present in `AdaptiveShell` |

**60fps guardrails:**
- Wrap paint-heavy media widgets (waveform, EQ, spectrum, lyrics) in `RepaintBoundary` (already done in shell).
- Use `TickerMode` to disable offstage tabs (already done).
- Use `CustomPainter` with `shouldRepaint` only when `PlaybackSnapshot` changes (existing widgets already do this).
- Respect `MediaQuery.disableAnimationsOf` and reduced motion (already done via `disableAnimations`, `liteMode`).

---

## 8. Phase-by-Phase Implementation Plan

Aligned with your existing roadmap (PLAN.md) and AGENTS.md gates (TDD, format, analyze, test, atomic commit).

### Phase 0 — Validation (already in progress)
No new UI work required here beyond confirming `forui` + `CustomPainter` media widgets render at 60fps on desktop/mobile.

### Phase 1 — Local-first core + Adaptive shell hardening (Weeks 2–4)
**UI tasks:**
1. [ ] Golden tests for `AdaptiveShell` at 360dp (compact), 700dp (medium), 1280dp (expanded), 1600dp (large) — verify sidebar vs bottom nav vs rail switching.
2. [ ] Add `WindowSizeClass`-driven breakpoint helper mirroring Metrolist `AdaptiveWidthBreakpoint` (COMPACT/MEDIUM/EXPANDED/LARGE) in `window_size_class.dart`.
3. [ ] Golden tests for each screen (Home, Library, Search, Settings, Album, Artist, Playlist, Now Playing) at all four breakpoints.
4. [ ] Verify 60fps waveform seekbar scrub + EQ curve on desktop and mobile (existing `CustomPainter` widgets).
5. [ ] Ensure `core_domain` purity (no Flutter/FFI/Drift imports) — unchanged by UI work.

### Phase 2 — DSP & lyrics (Weeks 5–6)
**UI tasks:**
1. [ ] 10-band EQ panel (`eq_panel.dart`) — match `MetroEqProfilePicker` presets; add preset picker dialog.
2. [ ] Word-synced karaoke lyrics (`karaoke_lyric_line.dart`, `lyrics_view.dart`) — line highlight + word bounce animation.
3. [ ] Lyrics side sheet + inspector lyrics tab.
4. [ ] EQ curve `CustomPainter` with drag handles; smooth `AnimatedContainer` value updates.

### Phase 3 — Plugin host & remote (Weeks 7–9)
**UI tasks:**
1. [ ] Plugins view (`plugins_view.dart`) — already exists; align list/style with Metrolist.
2. [ ] Token/login dialogs (`TokenLoginDialog`, `LoginDialog`, `DiscordLoginDialog`) — new auth dialogs.
3. [ ] Plugin settings subpage in Settings.

### Phase 4 — Discovery & hardening (Weeks 10–12)
**UI tasks:**
1. [ ] Podcast screen (`podcast_view.dart`) — new.
2. [ ] History screen (`history_view.dart`) — new.
3. [ ] Device connect side sheet (`DeviceConnectSideSheet`) — new.
4. [ ] Cast dialog (`DesktopCastDialog`) — new.
5. [ ] Context menus (`ItemContextMenu`), song swipe actions — new.
6. [ ] Keyboard shortcuts overlay (`ShortcutsOverlay`) — new.
7. [ ] Sidebar reorder/edit — new.
8. [ ] Full golden regression suite + device validation (Android, Linux, Windows, macOS, iOS).
9. [ ] `flutter test --update-goldens` review + commit.

---

## 9. File-by-File Task List (app_ui package)

### New files
- `lib/src/screens/podcast_view.dart`
- `lib/src/screens/history_view.dart`
- `lib/src/widgets/podcast_episode_tile.dart` (new)
- `lib/src/widgets/history_list_item.dart` (new)
- `lib/src/widgets/eq_profile_picker_dialog.dart` (new — Metrolist `MetroEqProfilePicker`)
- `lib/src/widgets/device_connect_sheet.dart` (new — Phase 4)
- `lib/src/widgets/cast_dialog.dart` (new — Phase 4)
- `lib/src/widgets/item_context_menu.dart` (new — Phase 4)
- `lib/src/widgets/shortcuts_overlay.dart` (new — Phase 4)
- `lib/src/widgets/editable_sidebar.dart` (new — Phase 4)
- `test/golden/` golden tests for all screens at 4 breakpoints (new)

### Existing files to align with Metrolist UX
- `lib/src/shell/adaptive_shell.dart` — add Metrolist-style top bar search inset, ambient wash already present
- `lib/src/widgets/mini_player.dart` — drag-to-expand parity with `Miniplayer.kt`
- `lib/src/widgets/eq_panel.dart` — preset picker + `MetroEqProfilePicker` parity
- `lib/src/widgets/up_next_queue_sheet.dart` — `DesktopQueueContent` parity
- `lib/src/widgets/lyrics_view.dart` + `karaoke_lyric_line.dart` — `DesktopLyricsContent` / `ActiveLyricsLine` parity
- `lib/src/theme/studio_dark_theme.dart` — Metrolist preset default accent sky `#38BDF8` (already present)
- `lib/src/theme/now_playing_palette.dart` — artwork seed extraction parity with `ThemeColorExtractor`

---

## 10. Verification Gates (per AGENTS.md)

Before marking any task complete:

1. TDD: failing test written first and observed failing; minimal implementation makes it green; no existing assertion weakened.
2. Run `.agents/skills/tdd-guardrail-enforcer/scripts/verify_all.sh` — resolve every analyzer warning, clippy lint, and test failure.
3. Format: `dart format --output=none --set-exit-if-changed .` across all Dart/Flutter packages.
4. Analyze: `dart analyze --fatal-infos` (core_domain) / `flutter analyze --fatal-infos` (app_ui).
5. Tests: `dart test` (core_domain) / `flutter test` (app_ui).
6. `core_domain` purity check — no forbidden imports.
7. Golden/device verification for UI changes (`flutter test --update-goldens`, inspect visual diff).
8. Atomic commit: tests + implementation + doc updates in one commit — only when the user asks.

---

## 11. What NOT to Port (out of scope)

Per AGENTS.md "Phase 0 Truths" and your architecture:
- **Video renderer / WebView token flows** — `VideoRenderer`, `WindowsTokenWebView`, `YoutubeTokenWebView`: defer (libmpv audio focus, YouTube cipher deferred).
- **Last.fm artist browser** — defer.
- **Listen Together** — defer.
- **Desktop native title bar / tray / dock / menubar** — OS-managed in Flutter; skip or minimal.
- **Crash recovery dialogs / Wayland failure** — engine-layer, not UI port.
- **Room/JDBC SQLite on desktop** — your `core_data` uses Drift; not a UI concern.

---

## Next Step

To begin implementation, confirm which phase/screen you'd like to start with (e.g., Phase 1 golden tests + breakpoint helper, or a specific Metrolist screen like `HomeScreen` → `home_view.dart`), and I'll write the failing test first per the TDD gate, then implement.
