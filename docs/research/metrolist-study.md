# Metrolist Study — Player, Now Playing & Music Streaming

**Source:** <https://github.com/metrolistgroup/metrolist> (cloned to `/tmp/opencode/metrolist`)
**Protocol library:** <https://github.com/MetrolistGroup/innertubex> (cloned to `/tmp/opencode/innertubex`)
**Commit studied:** `41fa0a1` ("feat(ios): add Cast playback"), branch `main`
**InnerTubeX commit:** `96a4731` — matches the `innerTubeXVersion` pin exactly
**Language / stack:** Kotlin Multiplatform + Compose Multiplatform (Android / iOS / Windows / macOS / Linux)
**License:** GPL-3.0 — **patterns only, no code copied.**
**Date of study:** 2026-12-11

---

## 0. Executive summary

Metrolist is a YouTube Music client with ~6 000 commits of production hardening. The interesting
part is not the YouTube protocol — it is **how they made a network music player survive the
network**: a categorised failure taxonomy, a declarative bounded recovery budget, warm
replacement players, lease-based caches, and a diagnostics log that a normal user can read and
export.

Our project is a **local-first Flutter player with pluggable remote sources**. We cannot adopt
their SABR/PO-token machinery (YouTube-specific) and should not copy their file layout (their
`PlayerScreen.kt` is 218 KB; ours is already at the limit at 2 452 lines). But roughly **15 ideas
transfer cleanly**, ranked below.

**Top 5 picks:**

| # | Idea | Why it matters for us |
|---|---|---|
| 1 | **Bounded recovery budget** as a first-class object | Our plugin failover is currently ad-hoc. One budget object gives a hard cap on attempts + a wall-clock deadline + a URL-refresh allowance, and makes "give up" a decision instead of an accident. |
| 2 | **Failure categorisation → declarative action mapping** | Turn plugin/stream errors into a small enum, then map category → action in one pure function. Recovery stops being scattered `if (error is ...)` chains. |
| 3 | **Char-bounded log export with "older events omitted"** | Our `buildExportText` can produce an unbounded paste. Metrolist caps by *characters*, drops oldest first, and inserts an explicit marker. |
| 4 | **Visibility-gated stream collection** | Metrolist only subscribes to a `StateFlow` while the player is actually on-screen (`collectWhilePlayerActive`). Our `PlayerController` streams are always live; the Now Playing overlay being closed should cost nothing. |
| 5 | **Lease-based cache ("clear cache never breaks playing audio")** | Clearing the cache removes future *lookups* but not bytes still leased by an attached reader. Directly applicable to our Drift index + Rust scanner + local files. |

---

## 1. Project shape

```
metrolist/
├── shared/src/commonMain/     # ~90 % of the app: models, playback, UI
│   ├── playback/               # 47 files — the playback engine core
│   ├── ui/player/              # 18 files — Now Playing
│   ├── youtube/playback/       # stream resolution, PO tokens, event log
│   ├── api/lyrics/             # 20 providers + AI translation
│   └── ui/components/sliders/  # progress slider family
├── androidApp/                 # Media3 ExoPlayer service (MusicService.kt = 210 KB)
├── desktopApp/ + shared/src/desktopMain/   # FFmpeg (JavaCPP) + PipeWire/Java Sound
├── iosApp/ + shared/src/iosMain/           # AVFoundation + MTAudioProcessingTap
├── listenTogetherProto/        # protobuf sync (host + guests)
├── metroproto/                 # upstream protobuf submodule
└── opusDecoder/                # vendored Media3/libopus JNI
```

Three distinct playback engines, one shared *policy* layer:

| Platform | Engine | DSP path |
|---|---|---|
| Android | Media3 `ExoPlayer` | Media3 `AudioProcessor` chain on PCM16; hardware offload when eligible |
| Desktop | FFmpeg via JavaCPP | `AudioRenderer` → silence skip → normalisation → PCM16 → PipeWire (Linux) / Java Sound |
| iOS | `AVPlayer` | `MTAudioProcessingTap` attached via `AVAudioMix`, only when a filter actually needs it |

**Architectural lesson:** the *policy* (crossfade curves, recovery decisions, sleep-timer fade,
normalisation maths, queue semantics) lives in `commonMain` as pure functions. Only the *plumbing*
is platform-specific. That is exactly the split our `core_domain` / `core_data` / `audio_engine`
/ `app_ui` monorepo already enforces — worth keeping as a green check.

---

## 2. How music streaming works

### 2.1 The resolution layer

`StreamResolver.resolve(videoId, hints, audioQuality) → PlaybackResource`

A `PlaybackResource` is a **resolved, ready-to-play descriptor**, not a URL:

```kotlin
data class PlaybackResource(
    val videoId: String,
    val url: String,
    val headers: Map<String, String>,
    val loudnessDb: Double?,
    val expiresAt: Instant?,
    val contentLengthBytes: Long?,
    val itag: Int?, val mimeType: String?, val codecs: String?, val bitrate: Int?,
    val durationSeconds: Long?,
    val clientName: String,     // which InnerTube client profile produced it
    val profileId: String,      // e.g. "ANDROID__nopo"
    val requireBoundedRange: Boolean,
    val playbackTracking: PlaybackTrackingData?,   // watch-time reporting
    val sabrBootstrap: SabrBootstrap?,              // chunked transport
    val sabrTokenSupplier: (suspend () -> ByteArray?)?,
    val isLive: Boolean,
    ...
) {
    val isDirectFile get() = ...
    val isSabr get() = sabrBootstrap != null
    val hasVideo get() = hasDirectVideo || hasSabrVideo
}
```

Two things stand out:

1. **Discriminators are computed properties, not flags.** `isSabr`, `isDirectFile`,
   `isMuxedProgressive`, `hasVideo` are derived, so a new resource variant can't disagree with
   itself. → *Our `Track` / plugin contract should derive capabilities the same way.*

2. **`hasSameSabrAudio(other)`** compares two resources for *identical encoded audio* (same format,
   track id, DRC flag, mime type, duration, length). This is the predicate that lets a recovery
   hand off a prepared stream without re-decoding. → *We need an equivalent "same media, different
   transport" check if we ever implement our own proxy/cache.*

**Client profiles and tokens.** YouTube exposes several "clients" (Android, iOS, web, TV, VisionOS).
Each has a token policy. Metrolist tracks profile health per client and *excludes* a profile that
just failed so the next resolution tries a different one. The token itself (PO token) may be minted
**while the stream is already running** — the bootstrap carries a `sabrTokenSupplier` that the
streamer consults when it reaches ~80 s of media.

### 2.2 The chunked (SABR) transport

`SabrAudioStream.chunks() → Flow<SabrChunk>`, each chunk carrying
`startRange`, `endRangeExclusive`, `startMs`, `durationMs`, `sequenceNumber`, `isInitialization`.

`collectSabrAudio` enforces the invariants that make a chunked transport trustworthy:

```kotlin
if (chunk.startRange != written || chunk.endRangeExclusive > min(contentLength, maxBytes))
    throw IncompleteAudioDownloadException("SABR audio has an invalid byte range")
write(written, chunk.data, chunk.data.size)
written = chunk.endRangeExclusive
```

…then, at the end, checks the **media duration**, not just the byte count:

```kotlin
if (written < 1024L ||
    (contentLength != null && written != contentLength) ||
    (expectedDurationMs != null &&
       abs(endMs - expectedDurationMs) > maxOf(2000L, expectedDurationMs / 100)))
    throw IncompleteAudioDownloadException("SABR audio ended before the complete track was downloaded")
```

**Lesson:** a byte-complete stream can still be musically truncated. Validating *duration* against
the expected track length is the check that catches it. → *Our download/capture path should assert
duration, not just size.*

### 2.3 The desktop SABR → FFmpeg bridge (the best engineering in the repo)

`SabrInputStream` is a seekable `InputStream` that FFmpeg reads from while a coroutine producer
writes SABR chunks into a temp file. This is the piece worth studying hardest.

```
FFmpeg demuxer ──read(byte[])──▶ SabrInputStream ──▶ RandomAccessFile (temp cache)
                                          ▲
                        SABR producer ────┘   (writes chunks at their byte offsets)
```

**a) Byte-level overlap validation.** If the server re-sends bytes we already hold, they must match
*exactly*:

```kotlin
cache.cachedRanges.forEach { cachedRange ->
    val overlapStart = maxOf(chunk.startRange, cachedRange.first)
    val overlapEndExclusive = minOf(endRangeExclusive, cachedRange.last + 1L)
    if (overlapStart < overlapEndExclusive) { /* byte-compare 8 KiB at a time */ }
}
// mismatch ⇒ SabrProtocolException("… differs from cached byte N")
```

**b) Seek preroll.** On a seek the producer restarts **10 s before** the target
(`DEFAULT_SEEK_PREROLL_MS = 10_000`) so the container has an init segment and pre-roll audio.
A restart only happens if the target is more than 15 s ahead
(`SEEK_RESTART_THRESHOLD_MS = 15_000`).

**c) Two different timeouts.** Startup timeout **15 s** (no media at all yet) vs read timeout
**90 s** (media was flowing, then stalled). Same failure, different diagnosis.

**d) Reference-counted backing store.** `CacheBacking` is an `AtomicInteger` refcount over a
temp `RandomAccessFile`. A replacement stream can **inherit already-downloaded bytes**:

```kotlin
fun shareCachedDataFrom(source: SabrInputStream) {
    // Only unopened replacements can acquire backing; no replacement-to-source lock nesting.
    source.backing.retain()
    CacheSnapshot(source.backing, source.cachedRanges.toList(), source.cachedChunkEndTimes.toMap(), source.completed)
}
```

This is what makes recovery *fast*: the warm replacement starts from the bytes we already paid for.

**e) Producer suspension.** `suspendProducer()` / `resumeProducer(position)` stop and restart the
network fetch when the user pauses — the cached bytes stay, the connection does not.

**f) Complete capture promotion.** `retainCompleteCapture()` returns a `CompleteCapture` only when
the cached ranges are exactly `0 until size` — a single contiguous range from byte 0. Anything
partial is not published.

### 2.4 Failure taxonomy and bounded recovery

`PlaybackFailureCategory` — 13 categories:

```
CDN_FORBIDDEN, TOKEN, URL_EXPIRED, DECODER, SABR_PROTOCOL, SABR_ATTESTATION,
TIMEOUT, RATE_LIMIT, NETWORK, RENDERER, PLAYABILITY, UNAVAILABLE, UNKNOWN
```

Classification is layered — HTTP status first, then exception-type walking:

```kotlin
fun fromHttpStatus(status: Int) = when (status) {
    401, 407 -> TOKEN
    403      -> CDN_FORBIDDEN
    404, 410 -> URL_EXPIRED
    408      -> TIMEOUT
    425      -> NETWORK
    429      -> RATE_LIMIT
    else     -> if (status in 500..599) NETWORK else UNKNOWN
}
```

`PlaybackRecoveryBudget` — the hard cap:

```kotlin
PlaybackRecoveryBudget(
    requestsRemaining = 2,
    attemptsRemaining = 3,
    deadlineAtMs      = nowMs + 30_000L,
    urlRefreshesRemaining = 2,
)
```

`PlaybackRecoveryPolicy.decide(category, budget, now, resource, position)` is a **pure function**
mapping category → action:

| Category | Action |
|---|---|
| `CDN_FORBIDDEN` | `RELOAD_PLAYER_CONFIG` (once) → else `REFRESH_URL` |
| `TOKEN`, `SABR_ATTESTATION` | `REFRESH_TOKEN` |
| `URL_EXPIRED` | `REFRESH_URL` |
| `SABR_PROTOCOL` | `RETRY_CLIENT` |
| `TIMEOUT` | `RETRY_SAME_URL` → `RETRY_CLIENT` if already retried |
| `NETWORK` | `INVALIDATE_NETWORK` |
| `RATE_LIMIT`, `UNAVAILABLE` | `NONE` (stop) |
| `DECODER`, `RENDERER` | `REBUILD_RENDERER` |
| `PLAYABILITY`, `UNKNOWN` | `RETRY_CLIENT` |

Two subtle rules in `recoveryExclusions`:
- A failed profile is **excluded** from the next resolution → the resolver picks a different client.
- If the stream is far enough in (≥ 45 s of media), `TokenlessStreamRenewal` also excludes the
  *tokenless* profiles, forcing a tokenised renewal.

### 2.5 Watchdogs

```kotlin
class PlaybackProgressWatchdog(timeoutMs = 12_000, endToleranceMs = 2_000) {
    // fires when the position has not moved for 12 s while progress was expected
    // suppressed within 2 s of the end (that is a normal end, not a stall)
}
```
plus `WARM_REPLACEMENT_STALL = 1_500 ms` — a replacement player that has not started producing in
1.5 s is considered failed.

And a bounded auto-skip: `PlaybackFailureAutoSkip.kt` limits consecutive skips to **3**; **30 s**
of healthy media progress rearms the budget.

### 2.6 Cache model

`docs/audio-cache.md` + `AudioCacheManager.kt` (86 KB):

- **Leases.** "Readers hold leases. Clearing a cache removes future lookup without deleting bytes
  still used by an attached player. Release the final owner before reclaiming its file."
- **Pre-cache** resolves up to **two** upcoming tracks, fetching only the **first 1 MiB** of each
  direct stream (SABR streams are skipped — they cost more to warm up).
- A track **completes** its cache entry once playback passes **one third** of its duration.
- **Buffered fraction on the seekbar** shows how far the track can play *without the network*.
  Crucially: *"A partial capture does not extend it, because its ranges need not be contiguous and
  bytes do not map to playback time for variable-bitrate audio."* — they only show the full buffer
  when the capture is **complete**.
- **Publication is atomic.** "Publish only validated complete audio. Keep temporary files separate
  from visible entries and replace metadata and files together."

### 2.7 Audio processing chain

Desktop (`docs/audio-processing.md`):

```
FFmpeg decode
  → AudioRenderer: EQ + gain
  → silence skipping
  → normalisation
  → user volume + crossfade gain
  → PCM16
  → PipeWire ring (Linux) | Java Sound (Win/macOS/fallback)
```

- **Equal-power crossfade**, not linear:
  ```kotlin
  fun playbackCrossfadeGains(progress: Float): Pair<Float, Float> {
      val angle = progress * (PI.toFloat() / 2f)
      return cos(angle) to sin(angle)
  }
  // "amplitude-linear gains dip 3 dB mid-fade"
  ```
- **10 ms gain ramp** on every volume/fade change → no clicks.
- **DSP bypass** when filters and gains are at unity and the limiter has released — returns the
  original PCM block without copying.
- **Normalisation** is LUFS-based:
  ```kotlin
  val gainMb = ((level.targetLufs - measuredLufs) * 100.0).toInt().coerceIn(-1500, 300)
  return 10.0.pow(gainMb / 2000.0).toFloat()
  ```
- **Sleep timer** fades over 60 s; "finish current song" arms an end-of-song stop and cancels the
  crossfade. `SleepTimerController` polls at **500 ms** *only while someone is subscribed*:
  ```kotlin
  val waitMs = if (subscribers > 0 || untilFade == 0L) updateIntervalMs else untilFade
  withTimeoutOrNull(waitMs) { _state.subscriptionCount.first { it != subscribers } }
  ```
  — a timer nobody watches costs nothing.

---

## 2.8 Where the music actually comes from

**One audio source: YouTube Music.** Everything else is *import-only* or *metadata-only*.

### Stage 1 — search & metadata: `music.youtube.com/youtubei/v1/*`

All catalogue traffic is the InnerTube API. Base `https://music.youtube.com/youtubei/v1/`, using the
**`WEB_REMIX`** client (67 of Metrolist's own client usages — it is the primary). Endpoints in use:

| Endpoint | Purpose |
|---|---|
| `search` | music search |
| `music/get_search_suggestions` | type-ahead (300 ms debounce) |
| `browse` | home feed, albums, artists, library shelves |
| `next` | playlist / shelf continuation paging |
| `player` | stream resolution — the call that returns audio URLs |
| `music/get_queue` | the queue |
| `account/account_menu`, `account/accounts_list` | account switching |
| `like/like`, `like/dislike`, `like/removelike` | ratings |
| `subscription/subscribe` | subscriptions |
| `feedback` | play reporting |
| `playlist/create`, `playlist/delete`, `browse/edit_playlist` | playlist edits |
| `get_transcript` | captions → lyrics (public web key, not a credential) |
| `comment/*` | comments |

Alternate origins for the same API: `www.youtube.com`, `m.youtube.com`, `studio.youtube.com`.

### Stage 2 — the audio bytes: `*.googlevideo.com`

- **Direct progressive** — `https://rrN---sn-xxx.googlevideo.com/videoplayback?...` (signed URL + HTTP Range).
- **SABR** (chunked) — the `/player` response returns a `serverAbrStreamingUrl`, which is
  **validated to be an HTTPS `*.googlevideo.com/videoplayback` endpoint** before use
  (`requireAllowedSabrUrl`). The URL always comes from YouTube; it is never constructed locally.

### Client profiles — they impersonate many YouTube apps

`PlaybackClientCatalog` carries ~30 profiles, each a different YouTube client identity with its
own API key, user-agent, device fingerprint and token rules:

```
WEB_REMIX, WEB, WEB_SAFARI, MWEB, WEB_CREATOR, WEB_KIDS,
ANDROID, ANDROID_MUSIC, ANDROID_CREATOR, ANDROID_VR (×4 versions),
IOS, IPADOS, TVHTML5, TVHTML5_SIMPLY, TVHTML5_SAMSUNG,
WEB_EMBEDDED_PLAYER, VISIONOS, VISIONOS_0_1
```

…each with a `_SABR` variant, and each with an `__nopo` ("no PO token") variant.

`PlayerClientDirector` requests **several `/player` responses in parallel** and picks the best. A
profile that fails is **excluded** from the next resolution (`ClientHealthTracker` remembers it).
The `__nopo` suffix is a neat trick: the *same* client identity with and without a token
requirement, so the resolver can fall back tokenised → tokenless without hardcoding a second client.

The token is a **PO token** (Proof-of-Origin) — a BotGuard / WebView attestation bound to the video
ID and visitor data. It is minted in a **WebView** (`BotGuardPoTokenMinter.kt`,
`PageBoundPoTokenMinter.kt`) and can arrive *mid-stream*: the SABR bootstrap carries a
`sabrTokenSupplier` that the streamer consults once it reaches ~80 s of media.

### Everything else they reach out to

| Purpose | Hosts |
|---|---|
| **Lyrics** (20 providers) | `lrclib.net`, `lrc.red`, `lyrics.paxsenix.org`, `lyrics.kugou.com`, `unison.boidu.dev`, `lyrics-api.boidu.dev`, YouTube captions, Apple Music |
| **Lyrics translation** (AI) | `openrouter.ai`, `api.anthropic.com`, `api.openai.com`, `generativelanguage.googleapis.com`, `api.x.ai`, `api.perplexity.ai`, `translate.googleapis.com` |
| **Animated canvas** | `music.apple.com` / `amp-api.music.apple.com` / `itunes.apple.com`, Spotify canvas, YouTube music video |
| **Artwork** | `yt3.googleusercontent.com`, `i.ytimg.com` |
| **Scrobbling** | `ws.audioscrobbler.com` (Last.fm), `api.listenbrainz.org` |
| **Playlist import** (read-only) | `open.spotify.com`, `music.apple.com` + `api.music.apple.com`, `api.deezer.com`, `listen.tidal.com`, `music.amazon.com`, generic XSPF/M3U |
| **Shazam recognition** | `amp.shazam.com` |
| **SponsorBlock** | `sponsor.ajay.app` |
| **Discord Rich Presence** | `discord.com` |

### The nuance worth noticing

Metrolist reaches into **Spotify, Apple Music and Deezer for metadata and artwork, never for
audio**. `CanvasContentSource` makes this explicit — `SPOTIFY_CANVAS`, `YOUTUBE_MUSIC_VIDEO`,
`APPLE_MUSIC` are all *visual* layers that play over YouTube's audio.

**Architecture: one audio provider, many metadata providers.**

> **⚠️ Scope warning for our project.** Metrolist is **not** an architecture reference for our
> plugin model. Our `plugin_host` has OpenSubsonic, Jellyfin, WebDAV, Radio Browser, Internet
> Archive and Audius — *real* streaming backends with different auth, different byte-range support
> and different failure modes. Metrolist's single-provider model is simpler than ours by an order
> of magnitude. Only two things transfer: the **`PlaybackResource` descriptor shape** (our plugin
> contract should return a descriptor, not a bare URL, so the engine can pick a range/caching
> strategy per source) and the **profile-exclusion + budget** idea. Everything else (SABR, PO
> tokens, BotGuard, InnerTube) is YouTube-specific and would push us directly against
> PLAN.md §2's *"Do not bundle Deno on Android… Keep YouTube external."*

---

## 3. How Now Playing works

### 3.1 File map

| File | LOC | Role |
|---|---|---|
| `PlayerScreen.kt` | 218 K | Orchestrator: state, gestures, all platforms |
| `QueueScreen.kt` | 90 K | The queue sheet |
| `PlayerLayout.kt` | 115 K | Tablet / landscape layouts, action row, lyrics |
| `PlayerArtworkBackground.kt` | 46 K | Blurred / gradient artwork background |
| `FullscreenArtworkBleed.kt` | 33 K | Fullscreen artwork mode |
| `PlayerBottomControls.kt` | 16 K | Transport row |
| `PlayerProgressSlider.kt` | 12 K | Progress slider + interpolation |
| `PlayerArtistLine.kt` | 12 K | Scrolling artist/title line |
| `CanvasLayers.kt` | 7 K | Animated canvas (Apple Music / Spotify / YT video) |
| `PlayerTrackPresentation.kt` | 6 K | Artwork load/hold model |
| `PlayerArtworkHandoff.kt` | 2.6 K | Mini-player → full-player artwork handoff |

### 3.2 Now Playing is a **bottom sheet**, not a route

The mini-player and the full player are the **same content** at different sheet states. A
`BottomSheetState` drives everything:

```kotlin
val isPlayerContentVisible by remember(bottomSheetState) {
    derivedStateOf { bottomSheetState.value > bottomSheetState.collapsedBound && !bottomSheetState.isCollapsed }
}
```

That single boolean then gates: system-bar hiding, flow collection, artwork prefetch, back handling.

### 3.3 Visibility-gated collection

```kotlin
internal fun <T> StateFlow<T>.collectWhilePlayerActive(active: Boolean = LocalPlayerContentActive.current): State<T> =
    key(this, active) {
        produceState(value) { if (active) collect { value = it } }
    }
```

Used on **every** player stream:

```kotlin
val uiState by viewModel.uiState.collectWhilePlayerActive(isPlayerContentVisible && isScreenVisible)
val volume by playerConnection?.volume?.collectWhilePlayerActive(isPlayerContentVisible && isScreenVisible)
val playbackResource by playerConnection?.currentPlaybackResource?.collectWhilePlayerActive(...)
```

**A closed player costs zero recompositions.** This is the single highest-value performance
technique in their Now Playing code.

### 3.4 Progress interpolation and **adaptive tick rate**

Position is interpolated between coarse engine samples using a monotonic clock:

```kotlin
val displayedPositionState = produceState(...) {
    var sampledPosition = viewModel.currentPosition.value
    var sampleMark = TimeSource.Monotonic.markNow()
    while (true) {
        val newSample = viewModel.currentPosition.value
        if (newSample != sampledPosition) { sampledPosition = newSample; sampleMark = TimeSource.Monotonic.markNow() }
        value = interpolatePlaybackPosition(sampledPosition, sampleMark.elapsedNow(), latestSpeed, latestDuration)
        ...
    }
}
```

And the **poll interval scales with how fast the progress covers pixels**:

```kotlin
fun progressStepDelayMs(durationMs: Long, lengthPx: Int, playbackSpeed: Float): Long {
    if (durationMs <= 0L || lengthPx <= 0) return 250L
    val speed = playbackSpeed.takeIf { it.isFinite() }?.coerceAtLeast(0.02f) ?: 1f
    return ceil(durationMs.toDouble() / lengthPx / speed).toLong().coerceIn(50L, 500L)
}
```

A 3-minute song on a 1200 px bar at 1× → **150 ms** ticks. A 30-second clip → **50 ms** (clamped).
A 30-minute drone → **500 ms** (clamped). The clock updates *just* often enough to move one pixel.

They also **suspend collection** when the tick is slow, instead of busy-looping:

```kotlin
if (stepDelayMs <= 50L) delay(stepDelayMs)
else withTimeoutOrNull(stepDelayMs) {
    viewModel.currentPosition.first { it != sampledPosition && abs(it - value) >= 1_000L }
}
```

### 3.5 Pending-seek acknowledgement

The slider shows the **requested** position, not the engine's lagging position, until the engine
catches up:

```kotlin
val pendingSeek by rememberPendingSeekPosition(
    songId = songId, durationMs = duration,
    enabled = canSeek && !isLive && duration > 0L,
    position = { sampledPositionState.value },
    renderedPosition = { displayedPositionState.value },
)
val displayedSecond = when {
    isDraggingSlider -> (sliderValue * duration).toLong() / 1000L
    pendingSeek != null -> pendingSeek!!.targetMs / 1000L
    else -> currentSecond
}
```

`PendingSeekPosition` records both `targetMs` and `previousPositionMs` — so the app can detect a
*rejected* seek and snap back.

### 3.6 Slider styles

Five styles from `SliderStyle`: `DEFAULT`, `DEFAULT_BUFFERED`, `SQUIGGLY`, `WAVY`,
`LINEAR_WAVY`. A hard rule in `AGENTS.md`:

> "DEFAULT (Standard) player seek bars must use the stock Material 3 `Slider`; never replace or
> restyle its thumb or track or change its dimensions. Passing the player palette through `colors`
> is the only allowed customization."

The custom styles are implemented as a **custom `track` slot** while keeping the stock `Slider`
behaviour (gestures, a11y, focus) — only the drawing is replaced.

### 3.7 Artwork handling

- **Hold the old artwork while the new one loads** (`retainWhileArtworkLoads`) so the screen never
  flashes empty.
- **Hand off mini → full** through a shared `PlayerArtworkHandoff` object plus a *URL match*
  (`miniPlayerArtworkMatches` compares bucketed URLs). The full player can render before the
  decode finishes because the mini player publishes the bitmap.
- **Crossfade driven by playback progress** via `SeekableTransitionState`:
  ```kotlin
  when (val next = playerBackgroundTransition(thumbnailUrl, transitionState.targetState, artworkCrossfade)) {
      is Animate -> transitionState.animateTo(next.artworkUrl)
      is Snap    -> transitionState.snapTo(next.artworkUrl)
      is Seek    -> transitionState.seekTo(next.fraction, next.artworkUrl)
  }
  ```
  The `Seek` case lets the **crossfade be scrubbed** — dragging the progress bar moves the
  background crossfade with it.
- **Prefetch adjacent artwork** (`adjacentArtworkUrls`) only while the screen is visible.

### 3.8 The Canvas layer (animated artwork)

Three simultaneous layers — `current`, `retained`, `fading` — with a 300 ms alpha crossfade:

```kotlin
listOfNotNull(current, retained, fading).distinctBy { it.key }.forEach { layer ->
    key(layer.key) {
        val fade by animateFloatAsState(
            if (layer.key in ready && (layer.key == current?.key || layer.key == retained?.key)) 1f else 0f,
            tween(CANVAS_CROSSFADE_DURATION_MS),
        )
        AnimatedCoverVideo(..., modifier = Modifier.fillMaxSize().graphicsLayer { alpha = fade })
    }
}
```

Failed URLs are remembered in a `failed` set and **never retried** for that song.

### 3.9 The "Classic" / Vintage transport (recently added, `23d57f4`)

A retro layout: `repeat | previous | ▶ | next | like`, each in a `Box(weight = 1f)` so the group
stays optically centred regardless of side buttons. The play button **morphs shape**:

```kotlin
val playPauseRoundness by animateDpAsState(
    targetValue = if (isPlaying) buttonSize / 3 else buttonSize / 2,
    animationSpec = tween(durationMillis = 90, easing = LinearEasing),
)
// .clip(RoundedCornerShape(playPauseRoundness)) → circle when paused, rounded-square when playing
```

And haptics are **event-typed**, not boolean:

```kotlin
haptics.toggle(!isPlaying)   // different haptic for on vs off
haptics.perform(HapticEvent.PRESS)
haptics.perform(HapticEvent.CONFIRM)
```

### 3.10 Haptics

`rememberMetrolistHaptics()` + `HapticEvent` enum (`PRESS`, `CONFIRM`, `toggle(bool)`).
Every interactive control calls it. This is a small detail that makes an app feel expensive.

---

## 4. The diagnostics log (directly relevant to our `talker` work)

### 4.1 Structured event, not a string

```kotlin
data class PlaybackEvent(
    val id: Long, val timestampMs: Long,
    val level: PlaybackEventLevel,        // DEBUG / INFO / WARN / ERROR
    val kind: PlaybackEventKind,          // 15 categories
    val message: String,
    val videoId: String?, val clientName: String?, val profileId: String?,
    val details: Map<String, String>,
)
```

`PlaybackEventKind`: `RESOLVE, CLIENT, STREAM, SABR, PLAYER, QUEUE, RECOVERY, TOKEN, CIPHER,
TRACE, NETWORK, IMPORT, SYNC, OTHER`.

**The `kind` is a structured field, not a message prefix.** Our current implementation encodes
subsystem in the message text (`"Now Playing: seek to 1:23"`), which means the Logs page cannot
filter by subsystem without string parsing.

### 4.2 Bounded ring buffer with throttled updates

```kotlin
class PlaybackEventBuffer(capacity: Int = 500) {
    private val entries = ArrayDeque<Lazy<PlaybackEvent>>(capacity)
    private val revision = MutableStateFlow(0L)

    val updates: Flow<List<PlaybackEvent>> = flow {
        revision.collect { emit(value); delay(250) }
    }.flowOn(Dispatchers.Default)
}
```

- **500 events max**, oldest dropped.
- `Lazy<PlaybackEvent>` so a dropped event never pays to be constructed.
- Updates are **throttled to 250 ms** — the UI does not rebuild 60×/s while logging.

### 4.3 Redaction at ingest

`redactDiagnosticText(text)` scrubs:
cookie headers, URL query strings, opaque URL path segments, auth schemes, `key=value` secrets,
opaque tokens, IPv4 **and IPv6** addresses.

It also has a **fast path**, which is a lovely detail:

```kotlin
// Every pattern needs ':', '=', whitespace, three dots or 40 characters; plain values skip the
// regex passes, which otherwise cost tens of milliseconds per playback event on slow phones.
if (text.length < 40 && text.count { it == '.' } < 3 && text.none { it == ':' || it == '=' || it.isWhitespace() }) text
else text.replace(COOKIE_HEADER_PATTERN, "$1=<redacted>").replace(URL_PATTERN) { ... }...
```

Our `redactSecrets` redacts at ingest **and** at export. Metrolist redacts at ingest only
(`record()` calls `redactDiagnosticText`), which means the *in-memory* buffer is already safe.
Worth matching: our re-export pass is a second line of defence, which is fine, but the ingest pass
should be the primary guarantee.

### 4.4 Duplicate error suppression

The same failure often arrives twice (framework handler + zone handler). Metrolist suppresses it:

```kotlin
private data class StructuredFailure(val tag: String, val exceptionType: String?, val errorHashCode: Int, val timestampMs: Long) {
    fun matches(tag: String, error: Throwable) =
        this.tag == tag && exceptionType == error::class.simpleName &&
        errorHashCode == error.hashCode() && now - timestampMs in 0..1_000
}
```

**Same tag + same exception type + same hash + within 1 second → drop.**

### 4.5 Char-bounded export

```kotlin
fun exportText(maxEvents: Int = 500, maxChars: Int = Int.MAX_VALUE): String {
    val header = buildString {
        appendLine("Metrolist application event log")
        appendLine("Exported: ${Instant.now()}")
        appendLine("Events: ${snapshot.size} of ${allEvents.size}")
        appendLine("Environment:")
        formatPlaybackLogDetails(playbackEnvironmentSnapshot()).lineSequence().forEach { appendLine(it) }
        appendLine("---")
    }
    // …then keep the newest lines that fit in maxChars…
    if (lines.size != snapshot.size) {
        val marker = "--- older events omitted ---\n"
        while (lines.isNotEmpty() && bodyLength + marker.length > availableChars) {
            bodyLength -= lines.removeFirst().length
        }
        return (header + marker + lines.joinToString("")).take(maxChars)
    }
}
```

### 4.6 Health telemetry without user data

`PlaybackClientStats` counts resolve outcomes **per client profile** and successes/failures **by
category**. It stores *only* catalog profile IDs and counters — **never video IDs**. Every fifth
launch it ships one Sentry log per profile and resets the counters.

### 4.7 The user-facing log page

`PlaybackEventLogSection` (a Settings section, exactly where ours lives):
- event count chip
- **split button**: share | copy
- clear button (error-container colour)
- monospaced black terminal-style list, 380 dp tall, `DragScrollableColumn`
- previews computed **off the main thread**:
  ```kotlin
  val previews by produceState(emptyList<Pair<Long, String>>(), events, formatTimestamp) {
      value = withContext(Dispatchers.Default) { events.takeLast(100).map { it.id to it.previewText(formatTimestamp) } }
  }
  ```

---

## 5. What we can take — ranked, with concrete targets

### P0 — high value, low risk, small diffs

| # | Idea | Our file | Change |
|---|---|---|---|
| P0.1 | **Char-bounded export** | `packages/app_ui/lib/src/logging/app_logger.dart` | Add `maxChars` to `buildExportText`; drop oldest lines, insert `--- older events omitted ---`. |
| P0.2 | **Structured `kind` field** | `app_logger.dart` | Add a `LogKind`/`subsystem` field to the record instead of parsing `"Now Playing: …"` prefixes. Enables filtering by subsystem. |
| P0.3 | **Duplicate-error suppression** | `error_handler.dart` | The same framework error is logged by `FlutterError.onError` *and* the zone handler. Suppress duplicates by (tag, exception type, hash) within 1 s — exactly Metrolist's rule. |
| P0.4 | **Throttled log UI updates** | `logs_view.dart` | `TalkerBuilder` rebuilds on **every** record. Throttle to ~250 ms so a chatty plugin can't melt the frame budget. |
| P0.5 | **Redaction fast path** | `log_redaction.dart` | Our `redactSecrets` runs regexes on every string. Add the same short-string guard. |
| P0.6 | **Plugin health counters** | `packages/plugin_host/` | Count resolve success/failure **per plugin profile**, never per track. Expose in Settings → Diagnostics and in the export header. |

### P1 — Now Playing experience

| # | Idea | Our file | Change |
|---|---|---|---|
| P1.1 | **Visibility-gated collection** | `player_controller.dart`, `now_playing_view.dart` | Add an `isNowPlayingVisible` flag; when the overlay is closed, stop subscribing to position/volume/etc. This is the biggest perf win available. |
| P1.2 | **Adaptive clock tick rate** | `smoothed_progress.dart` | Our `SmoothedProgress` ticks **every frame**. Keep that for the waveform painter (repaint-only, cheap), but drive the **text clock** from a separate notifier ticking at `ceil(duration/width/speed)` clamped 50–500 ms. |
| P1.3 | **Pending-seek acknowledgement** | `playback_seek_preview.dart`, `waveform_seekbar.dart` | We show the scrub preview during the drag. Extend it to hold the *requested* position after release until mpv's `time-pos` confirms, so the clock doesn't snap backwards. |
| P1.4 | **Seek feedback overlay** | `now_playing_view.dart` | Swipe the artwork to seek ±N s with a numeric overlay + haptic. Metrolist's `SeekFeedbackOverlay` + `nextSeekMultiplier`. |
| P1.5 | **Morphing play/pause shape** | `now_playing_view.dart` | Animate the play button's corner radius between circle (pause) and rounded square (play) over 90 ms. Cheap, and it reads as "designed". |
| P1.6 | **Typed haptics** | new `packages/app_ui/lib/src/haptics.dart` | `HapticEvent.press / confirm / toggle(bool)` so a toggle button feels different turning on vs off. |
| P1.7 | **Artwork hold-during-load** | `now_playing_view.dart`, `mini_player.dart` | Keep the previous artwork visible while the new one decodes; never flash empty. |
| P1.8 | **Scrub-driven background crossfade** | `now_playing_view.dart` | Our `NowPlayingPalette` already derives a palette from artwork. Drive the crossfade fraction from scrub progress so dragging the bar moves the background too. |

### P2 — Streaming & caching

| # | Idea | Our file | Change |
|---|---|---|---|
| P2.1 | **Bounded recovery budget** | `packages/plugin_host/lib/src/plugin_host.dart` | Introduce a `RecoveryBudget` (requests, attempts, deadline, url-refresh allowance) mirroring `PlaybackRecoveryBudget`. |
| P2.2 | **Failure categorisation** | `plugin_host` + `core_domain/lib/src/errors/domain_exception.dart` | A small enum (`token`, `forbidden`, `expired`, `timeout`, `rateLimit`, `network`, `decoder`, `unavailable`, `unknown`) + a pure `decide(category, budget) → action` function. |
| P2.3 | **Lease-based cache** | `packages/core_data/` | Clearing the cache removes future lookups but not bytes leased by an attached reader. Directly protects against "clear cache killed my playback". |
| P2.4 | **Duration validation on capture** | `rust/audio_indexer` + `core_data` | A byte-complete download can still be musically truncated. Validate the decoded duration against the expected track length before publishing. |
| P2.5 | **Pre-cache the next track** | `core_data` / `plugin_host` | Fetch the first ~1 MiB of the next track(s). Cheap, and enables a "buffered" lane on the seekbar. |
| P2.6 | **Buffered fraction on the seekbar** | `waveform_seekbar.dart` | Show how far the track can play offline — but only when the capture is **complete** (partial ranges don't map to time for VBR audio). |
| P2.7 | **Seek preroll** | `plugin_host/lib/src/local_stream_proxy.dart` | When resuming at a non-zero offset, restart the source ~10 s early so the container has an init segment + preroll. |
| P2.8 | **Equal-power crossfade** | future crossfade work | `cos`/`sin` gains, not linear — linear dips 3 dB mid-fade. |
| P2.9 | **LUFS normalisation via mpv** | `packages/audio_engine/lib/src/engine/mpv_audio_engine.dart` | mpv supports `replaygain` / `replaygain-preamp` / `replaygain-fallback`. Metrolist's formula `10^(gainMb/2000)` matches ReplayGain's dB→linear conversion. |
| P2.10 | **Warm replacement handoff** | `audio_engine` | When a stream must be replaced, prepare the candidate **muted**, follow the current position, and only promote on readiness — so a recovery never causes an audible gap. |

### P3 — Do **not** copy

| Metrolist does | Why we should not |
|---|---|
| 218 KB `PlayerScreen.kt`, 210 KB `MusicService.kt` | Our `now_playing_view.dart` is already 2 452 lines. **Split it** — but do not grow it toward theirs. Split into `now_playing/` (artwork, transport, lyrics, queue, actions). |
| No UI tests ("Do not add a test by default", "Never write tests that cover … layout, motion, timing") | Our AGENTS.md mandates strict TDD with `verify_all.sh`. Keep ours. Their policy is a deliberate trade-off for their CI budget, not a better practice. |
| YouTube-specific SABR / PO-token / BotGuard / InnerTubeX | Irrelevant to a local-first player with plugin sources. Do not let it pull us toward YouTube. |
| GPL-3.0 | We take **patterns**. No code, no naming, no string resources. |
| `PlaybackEventLog` also writing to Android `Timber` | We use `talker` only; a second sink duplicates records. |

---

## 6. Answers to the three questions asked

### "How does the player work?"

A **policy layer in pure Kotlin** decides *what* should happen (which client profile, whether to
renew the token, which recovery action, the crossfade curve, the sleep-timer fade, the
normalisation gain); a **platform layer** executes it (Media3 / FFmpeg / AVFoundation). The
seam is three pure functions worth copying verbatim in spirit:
`playbackCrossfadeGains`, `playbackNormalizationGain`, `PlaybackRecoveryPolicy.decide`.

The engine is always a **warm-swap pipeline**: current player + prepared replacement, muted,
position-following, promoted atomically. Recovery is **budgeted** (2 requests / 3 attempts /
30 s / 2 URL refreshes), **categorised** (13 failure kinds), and **profile-aware** (a failed
client profile is excluded from the next resolution).

### "How does Now Playing work?"

A **bottom sheet** over the app — mini-player and full player are the same content at different
sheet states. One `derivedStateOf` boolean (`isPlayerContentVisible`) gates system bars, flow
collection, artwork prefetch and back handling. Every stream is subscribed through
`collectWhilePlayerActive`, so a closed player costs nothing. Position is interpolated on a
monotonic clock at an **adaptive tick rate** that matches pixels-per-second. The slider shows the
*requested* position until the engine acknowledges. Artwork is **held** during loads and
**handed off** from the mini-player by object, not by re-fetch.

### "How does music streaming work?"

Resolution produces a **`PlaybackResource`** — URL + headers + expiry + loudness + client profile
+ optional chunked bootstrap + optional mid-stream token supplier. Two transports: **direct
progressive** (one URL, byte ranges) and **SABR** (a chunk flow with byte ranges *and* media
timestamps). The desktop SABR path splits producer/consumer around a refcounted temp-file cache,
validates overlapping bytes exactly, prerolls 10 s on seek, and promotes a capture only when the
range is exactly `0 until size`. Downloads validate **duration**, not just byte count. Caches are
**leased**, so clearing one never breaks an attached reader.

---

## 7. Suggested next steps (ours)

1. **P0 batch** — export cap, structured `kind`, duplicate suppression, throttled log UI.
   Small, self-contained, and they improve the logging work we just finished.
2. **P1.1 visibility gating** — measurable frame-budget win, low risk.
3. **P2.1/P2.2 recovery budget + failure taxonomy** — the structural fix for plugin failover.
   Pure-Dart, so it belongs in `core_domain` and is directly testable.
4. **Split `now_playing_view.dart`** — before it grows further. Target: `now_playing/`
   subdirectory with `artwork`, `transport`, `lyrics`, `queue`, `actions`.
5. **P2.3/P2.4 lease-based cache + duration validation** — protects the data we already store.

---

*Study performed against `main` @ `41fa0a1`. No Metrolist source was copied into this repository;
   all recommendations are independent re-implementations described in prose.*
