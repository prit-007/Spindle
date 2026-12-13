# Device Profile Validation Protocol

This document describes the on-device validation procedure for verifying
playback correctness, scroll performance, and thumbnail decode behavior on a
connected Android device.

## Prerequisites

- Android device connected via USB with USB debugging enabled
- `flutter` SDK installed and `flutter doctor` passing
- App built in `--profile` mode (AOT compiled, Impeller enabled)

## Step 1: Launch in Profile Mode

```bash
# Find your device ID
flutter devices

# Launch the app in profile mode
flutter run --profile -d <your_device_id>
```

Profile mode compiles AOT, uses Impeller by default, and provides accurate
frame timings. Do not use `--debug` for performance validation.

## Step 2: Clear Logcat and Start Monitoring

```bash
# In a second terminal
adb logcat -c
adb logcat | grep -E "Choreographer|AudioTrack|SkJpegCodec|Playback:" > logcat.txt &
```

## Step 3: Validation Scenarios

### Scenario 1: Scroll 463-song Library

**Action:** Open `LibraryView` and scroll rapidly through the full 463-song list.

**Pass Criteria:**
- `Choreographer` logs **zero** skipped-frame warnings
- `SkJpegCodec` decodes at **≤ 256×256** for list artwork (no 540×540 bursts)
- No jank or dropped frames during scroll

**Logcat filter:**
```bash
adb logcat | grep -E "Choreographer|SkJpegCodec"
```

### Scenario 2: Tap Track Inside 463-song Queue

**Action:** Tap any track within the 463-song library list (e.g.,
`[Songs.PK] 02 - Ek Villain - Banjaara`).

**Pass Criteria:**
- `AudioTrack` transitions with a **single `start`** call
- No repeated `pause` / `flush` loop
- `SectionMorphRoute` expands `MiniPlayer` → `NowPlayingView` smoothly
- Morph animation runs at 90Hz (or device refresh rate)

**Logcat filter:**
```bash
adb logcat | grep -E "AudioTrack|Playback:"
```

### Scenario 3: Play a 0:00 VBR Track

**Action:** Find and play a VBR-encoded track that reports `Duration.zero`
in its metadata.

**Pass Criteria:**
- Audio begins **immediately** (no skip)
- `NowPlayingView` self-heals the duration within **~100ms**
- Track does not get skipped or treated as completed at position 0

**Logcat filter:**
```bash
adb logcat | grep -E "Playback:|Coordinator:"
```

### Scenario 4: Thumbnail Decode Verification

**Action:** Scroll through `LibraryView` and `AlbumView` while monitoring
image codec activity.

**Pass Criteria:**
- `SkJpegCodec` shows decode dimensions of **256×256** for thumbnail artwork
- No repeated full-resolution (e.g., 540×540) decodes for list/mini-player art
- Full-resolution decode only occurs on `NowPlayingView` hero surface

**Logcat filter:**
```bash
adb logcat | grep -E "SkJpegCodec"
```

## Step 4: Collect Results

Save the logcat output:

```bash
adb logcat -d > validation_logcat.txt
```

Review the log for:
1. **Choreographer** skipped frames → should be 0
2. **AudioTrack** pause/flush cycles → should be 1 start per track transition
3. **SkJpegCodec** dimensions → ≤256×256 for list art, full-res only for hero
4. **Playback/Coordinator** logs → 0:00 tracks play and self-heal duration

## Expected Log Patterns

### ✅ Good (passing)
```
I/Choreographer( ...): Skipped 0 frames
I/AudioTrack( ...): start called for track t67
I/SkJpegCodec( ...): decode 256x256
I/PlaybackCoordinator( ...): self-healed duration for track t67: 0 -> 245000ms
```

### ❌ Bad (failing)
```
I/Choreographer( ...): Skipped 47 frames  // jank during scroll
I/AudioTrack( ...): pause, flush, pause, flush  // repeated cycle
I/SkJpegCodec( ...): decode 540x540  // full-res on list art
I/PlaybackCoordinator( ...): skipping track with duration 0  // 0:00 track skipped
```

## Troubleshooting

| Issue | Likely Cause | Fix |
|-------|-------------|-----|
| Choreographer skipped frames | Too much work on UI isolate | Move image decoding to isolates, use thumbnail cache |
| AudioTrack pause/flush loop | mpv playlist churn | Use `openItemAtomic` for single-track loads |
| 540×540 SkJpegCodec decodes | Full-res artwork on small surfaces | Use `thumbnailUri` for ≤160dp surfaces |
| 0:00 track skipped | `position >= duration` check | Treat `Duration.zero` as probing, not completion |

## Notes

- Profile mode disables hot reload and some debugging features
- Frame timings in profile mode are accurate but may differ slightly from release
- Test on a representative device (mid-range Android, not a flagship)
- Run each scenario multiple times to account for cold-start vs warm-cache behavior