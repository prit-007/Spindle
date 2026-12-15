# Android Auto Integration

## Requirements Summary
- Expose a browse hierarchy via `audio_service` (`BaseAudioHandler.getChildren` / `getMediaItem`) backed by Android `MediaBrowserServiceCompat`.
- Keep browse tree depth `<= 3` levels (`root` -> category -> playable item) so head units load without deep pagination lag.
- Top-level categories: `Recent`, `Albums`, `Artists`, `Playlists`, `Smart playlists`, `Radio stations`.
- Pure-Dart builder: `AndroidAutoBrowseTree.build(...)` in `packages/core_domain/lib/src/models/android_auto_tree.dart`.
- No network calls from `getChildren`: serve locally indexed metadata and cached artwork URIs; stream resolution happens on `playFromMediaId`.
