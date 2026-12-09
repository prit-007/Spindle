# Hardware Verification — Android Kill-Switch & Windows SMTC

## Android 60-second kill-switch check

Once an Android phone is attached over USB or wireless ADB:

```bash
# 1. Install and launch the app
flutter install
adb shell am start -n dev.musicplayer.player_app/.MainActivity

# 2. Start playback from the app UI, then turn the screen off

# 3. Verify the media session shows PLAYING (state=3)
adb shell dumpsys media_session | grep -A 15 "dev.musicplayer.player_app"

# 4. Verify the AudioService foreground service is active
adb shell dumpsys activity services | grep -i "AudioService"
```

**Expected results:**
- `dumpsys media_session` shows `state=PlaybackState {state=3 (PLAYING)}` after screen-off
- `dumpsys activity services` shows `foreground=true` for the AudioService
- Bluetooth disconnect pauses playback; reconnect resumes cleanly

If any check fails, trigger the 48-hour kill switch: replace `mpv_audio_kit` with `media_kit` behind the existing `AudioEngine` interface without touching UI or database code.

---

## Windows SMTC verification

`smtc_windows: ^1.1.0` is wired through `PlatformMediaBridge` (`apps/player_app/lib/platform_media_bridge.dart`), which feeds the single `PlaybackSnapshot` stream into Windows `SystemMediaTransportControls`.

**Verify on Windows:**
1. Launch the app and start playback
2. Open the Windows volume flyout / taskbar media controls
3. Confirm the track title, artist, and album appear
4. Confirm play/pause/next/previous media keys control playback
5. Confirm the lock screen shows the current track

---

## Unified media pipeline

| Platform | Backend | Wired via |
|----------|---------|-----------|
| Android / iOS / macOS | `audio_service` | `AudioServiceHandler` |
| Linux | `audio_service_mpris` | `AudioService.init` |
| Windows | `smtc_windows` | `PlatformMediaBridge` |

All platforms consume the same `AudioEngine.stateStream`, so media keys, lock screen, and taskbar controls always reflect one source of truth.
