# Spindle v1.3.5-metro — Release Notes

**Branch:** `feat/metrolist-ui-port`
**Tag:** `v1.3.5-metro`
**Date:** 2026-12-25
**Base:** v1.3.0 (2026-12-24)

This is an alternate branch release that ports the Metrolist reference UI onto the Spindle codebase, bringing desktop-grade adaptive chrome, contextual menus, and profile management to the Flutter/forui shell.

---

## Highlights

### Adaptive navigation shell (4 breakpoints)
The shell now renders the correct navigation primitive at every viewport width:

| Breakpoint | Width | Navigation | Player surface |
|------------|-------|------------|----------------|
| Compact | < 600dp | Bottom nav bar (Home / Library / Search / Settings) | Floating mini-player → fullscreen Now Playing |
| Medium | 600–840dp | Bottom nav bar | Bottom player bar + side sheets |
| Expanded | 840–1200dp | Sidebar rail (persistent) | Bottom player bar + inspector panel (queue + lyrics tabs) |
| Large | ≥ 1200dp | Sidebar rail (expanded) | Sidebar + content + inspector (lyrics + queue co-planar panes) |

Every screen has golden regression tests captured at all four breakpoints (`test/golden/`), so layout regressions are caught visually before merge.

### New screens
- **HistoryView** — listening history grouped by month (Today / Yesterday / weekday / month name), with search, recent/played-most sort + direction toggle, per-entry play, single-entry removal, multi-select, and 4s undo toast.
- **PodcastView** — podcast/creator hero with artwork, episode count/total duration, Play All / Shuffle / Save toggle, and an episode list with play and open-album actions.

### EQ Profile Manager
Bottom-sheet dialog (Metrolist `MetroEqProfilePicker` parity) to save the current DSP profile under a name, activate saved profiles, rename, and delete. Persisted via `LayoutConfig` / `onSaveLayoutConfig`. Reachable from Settings > Playback & DSP > "Manage Profiles".

### Device Connect Sheet
Shows the active audio backend/driver name and the currently selected output device, with a reset-to-default action. Reachable from Settings > Playback & DSP > "Device Connect".

### Item Context Menu
Cursor-positioned right-click (secondary press) context menu on any track row, offering:
- Play / Play Next / Add to Queue
- Start Radio
- Go to Album / Go to Artist
- Sleep Timer (15 min / 30 min / End of track)
- Don't Recommend (feeds the AI radio cooldown)
- Remove from Queue

### Keyboard Shortcuts Overlay (F1)
Press `F1` (or open from the shell) to open a grouped help sheet:
- **Playback:** Space (play/pause), M (mute), Shift+←/→ (seek ±5s), Shift+↑/↓ (volume ±5%)
- **Navigation:** Ctrl+1..4 (tabs), Alt+←/→ (back/forward), Escape (close sub-view)
- **Shell & commands:** Ctrl+K (command palette), Ctrl+I (inspector toggle), F1 (this help)
- **Mouse:** back/forward buttons for history navigation

### Sidebar reorder & edit (persisted)
The desktop sidebar is now built from `LayoutConfig.sidebarSections` (visibility + order). Clicking **Edit** in the sidebar header opens `LayoutEditorSheet(screenId: 'sidebar')` where you can show/hide items, reorder with up/down arrows, and reset to defaults. Changes persist via `onSaveLayoutConfig` / `onLoadLayoutConfig` (Drift `layout_configs` table).

### Swipe-to-remove with undo
Playlist track rows are now `Dismissible` (right-to-left swipe). Swiping removes the track with a 4s undo banner ("Removed <title>" + Undo button). Tapping Undo restores the track at its original index.

---

## Verification

All TDD + architecture gates pass (exit code 0):

| Gate | Status |
|------|--------|
| `core_domain` purity (no Flutter/FFI/Drift/io imports) | OK |
| `app_ui` isolation (no drift/mpv/media_kit/audio_service imports) | OK |
| `material_ui` allowlist (only allowlisted routing/dialog files) | OK |
| Rust clippy + tests (`audio_indexer`, `mornye_js`, `engine`) | 26 tests, all pass |
| Accessibility gate (K1–K5) | 4 tests, all pass |
| Drift codegen freshness (`build_runner build`) | OK |
| Dart/Flutter analyze (`--fatal-infos`) | All packages, no issues |
| Dart/Flutter tests | 442 tests, all pass |

## What's Deferred (per AGENTS.md "Phase 0 Truths")

- **Auth dialogs** (`TokenLoginDialog`, `LoginDialog`, `DiscordLoginDialog`) — require a WebView backend (`webview_flutter`) and OAuth flows for YouTube Music / Discord. Not yet wired; see `webview_backend_plan.md` if you want to implement them.
- **Video / cast** (`VideoRenderer`, `DesktopCastDialog`) — libmpv is audio-first; video rendering and cast discovery are out of scope for this release.
- **YouTube playback cipher solving** — explicitly deferred until the plugin interface is proven.
- **Last.fm artist browser, Listen Together** — engine/feature-layer work, not UI port.

## Upgrading from v1.3.0

No breaking changes. All v1.3.0 features remain intact; this release is purely additive UI/UX on top of the v1.3.0 codebase. The only behavioral change is that the desktop sidebar is now driven from persisted layout config (default layout is identical to v1.3.0: Home / Library / Search / Settings, all visible, in that order).

## Artifacts

No platform installers are produced for this alternate branch release. Install from source:

```bash
git checkout feat/metrolist-ui-port
git pull origin feat/metrolist-ui-port
cd packages/app_ui && flutter pub get
flutter build linux   # or windows / macos
```

F-Droid / desktop reproducible builds (AppImage / DMG / MSIX) are not part of this branch; they remain on `main` via the CI pipeline.

---

*Generated for v1.3.5-metro on 2026-12-25.*
