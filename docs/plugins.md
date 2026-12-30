# Spindle Source Plugins & Sandbox (`plugin_host` + `mornye_js`)

Spindle runs third-party streaming extensions inside an isolated capability-gated sandbox.

## `.mplug` Manifest & Capabilities

Every plugin declares a `PluginManifest`:
- `id`, `name`, `version`
- `capabilities`: `contentResolver`, `metadataProvider`, `audioSource`, `chartProvider`, `searchSuggestionProvider`
- `allowedDomains`: explicit host allowlist enforced by `AllowlistedHttpClient` (wildcards like `*` are rejected and flagged in `PluginsView`).

## `mornye_js` Sandbox

- Executes plugin JS inside QuickJS-NG (`rust/mornye_js`) off the Flutter UI isolate.
- Host-scoped cookie jar and domain-checked HTTP bridge prevent cross-domain cookie leakage or path traversal.

## Smart Replace Failover & YTM Radio

- `PluginHost.resolveWithFailover` tries enabled sources in user-configured priority order and surfaces `PluginSecurityException` cleanly if all mirrors fail.
- `YtMusicPlugin.fetchRadioTracks` calls `/youtubei/v1/next` with `playlistId = RDAMVM<videoId>` (resolving local FLAC seeds once via `searchTracks`).
- `YouTubeCipherSolver` caches parsed player-JS cipher solvers on disk (`yt_cipher_cache.json`) keyed by player script hash.
