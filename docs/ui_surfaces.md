# UI Surface Ownership

Each playback-adjacent surface has a single canonical owner per form factor.
Shared content widgets (`LyricsView`, `UpNextQueueBody`, `SignalPathPanel`) are
reused across form factors; only the host container differs.

| Form factor | Full lyrics | Full queue | Quick queue | Signal path |
|---|---|---|---|---|
| Mobile (`<840dp`) | Now Playing `Lyrics` sheet/tab | Now Playing `Queue` sheet/tab | Lightweight Up Next sheet from MiniPlayer (max 10 upcoming tracks, reorder handle, `Open full queue`) | Now Playing `Info` / Signal Path sheet |
| Desktop (`≥840dp`) | `DesktopInspector` `Lyrics` tab | `DesktopInspector` `Up Next` tab | `DesktopInspector` (no separate Up Next sheet) | `DesktopInspector` `Info` tab |
