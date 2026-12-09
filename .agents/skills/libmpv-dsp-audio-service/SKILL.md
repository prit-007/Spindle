---
name: libmpv-dsp-audio-service
description: Guides playback, FFmpeg filter graphs, equalizers, loudness normalization, crossfade, and OS media integration for the music player. Use when modifying AudioEngine, mpv_audio_kit/media_kit wrappers, audio_service foreground behavior, Android wake locks, Linux MPRIS, Windows SMTC, gapless playback, or EQ.
compatibility: Requires Flutter Android/Linux/Windows toolchains and libmpv binaries.
---

# libmpv + DSP + audio_service

## When to use

- Playback controls, queue loading, seek, position/duration streams.
- FFmpeg `lavfi` filters: `equalizer`, `loudnorm`, `alimiter`, `acrossfade`, `scaletempo2`.
- Android foreground service, wake locks, lockscreen, headphone buttons.
- Linux MPRIS / Windows SMTC.
- Gapless, crossfade, per-device DSP profiles.

## Engine contract

Implement the locked `AudioEngine` from `PLAN.md`. UI never sees `mpv` types.
Expose an immutable `PlaybackSnapshot` stream: `position`, `buffered`, `duration`,
`status`, `activeTrackId`.

## DSP chain

- 10-band parametric EQ via FFmpeg `equalizer` filters, chained in one `lavfi` graph.
- EBU R128 loudness via `loudnorm` (plus ReplayGain tag read as a fallback).
- Anti-clipping via `alimiter`.
- Tempo without pitch shift via `scaletempo2`.
- Keep one graph per output profile; apply preset changes without re-buffering the
  whole track. Presets must sound identical on Android/Linux/Windows/macOS.

## Crossfade vs gapless

- **Gapless:** pre-buffer next track ~10 s before EOF; sample-accurate handoff.
- **Crossfade:** dual-deck (two engine instances) with equal-power `sin`/`cos` curves.
- Test FLAC→Opus transitions explicitly; `--prefetch-playlist` alone can misreport
  duration across codec switches.

## OS media shell (mandatory from Phase 0)

- Wrap the engine in a single `audio_service` `BaseAudioHandler`.
- Android: foreground service hosting the Flutter engine, explicit wake lock on
  network streams, handle `onTaskRemoved`, do not let Back-from-root stop playback.
- Linux: MPRIS. Windows: SMTC. Verify with `adb shell dumpsys media_session`.

## On-device checklist (Phase 0 exit)

- [ ] 30-min screen-off playback, no dropout.
- [ ] Bluetooth disconnect pauses; reconnect resumes cleanly.
- [ ] Gapless FLAC→Opus transition.
- [ ] Live 10-band EQ change with no audible gap.
- [ ] Swipe from Recents does not kill the engine.
- [ ] `dumpsys media_session` shows active session + correct state.

## Rules

- No UI/theme imports in `packages/audio_engine`.
- No global mutable singletons; inject the engine.
- Desktop Linux: link `mimalloc` in `linux/CMakeLists.txt`.
- Dynamic-link `libmpv`; expose LGPL notices (see `foss-license-release-auditor`).
