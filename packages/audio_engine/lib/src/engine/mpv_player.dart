import 'package:core_domain/core_domain.dart';

/// The playback lifecycle reported by the native player.
enum MpvPlaybackPhase {
  /// Nothing loaded.
  idle,

  /// Opening the file or initialising the decoder.
  loading,

  /// A network or demuxer stall while a file stays loaded.
  buffering,

  /// Producing audio.
  playing,

  /// Loaded but not producing audio.
  paused,

  /// Reached the end of the queue.
  completed,
}

/// A normalized snapshot produced by an [MpvPlayer] adapter.
final class MpvPlayerSnapshot {
  /// Creates a snapshot.
  const MpvPlayerSnapshot({
    this.trackId,
    this.phase = MpvPlaybackPhase.idle,
    this.position = Duration.zero,
    this.duration = Duration.zero,
    this.buffered = Duration.zero,
    this.error,
  });

  /// Idle snapshot with no track.
  const MpvPlayerSnapshot.idle() : this();

  /// Active track id, when known.
  final String? trackId;

  /// Playback lifecycle.
  final MpvPlaybackPhase phase;

  /// Current playhead.
  final Duration position;

  /// Track duration reported by the engine.
  final Duration duration;

  /// Buffered ahead of the playhead.
  final Duration buffered;

  /// Error message when playback failed.
  final String? error;
}

/// A DSP stage handed to an [MpvPlayer].
sealed class MpvEffect {
  const MpvEffect();
}

/// One parametric equalizer band.
final class MpvEqEffect extends MpvEffect {
  const MpvEqEffect({
    required this.frequencyHz,
    required this.gainDb,
    required this.q,
  });

  final double frequencyHz;
  final double gainDb;
  final double q;
}

/// EBU R128 loudness normalization.
final class MpvLoudnormEffect extends MpvEffect {
  const MpvLoudnormEffect({
    this.integratedLufs = -16,
    this.truePeakDb = -1.5,
    this.loudnessRangeLu = 11,
  });

  final double integratedLufs;
  final double truePeakDb;
  final double loudnessRangeLu;
}

/// Anti-clipping limiter, defaulting to -0.5 dBFS.
final class MpvLimiterEffect extends MpvEffect {
  const MpvLimiterEffect({this.limit = 0.9440608762859234});

  final double limit;
}

/// A raw lavfi stage for filters the typed effects do not cover.
final class MpvRawEffect extends MpvEffect {
  const MpvRawEffect(this.entry);

  final String entry;
}

/// Native player boundary used by [MpvAudioEngine].
///
/// Keeping this interface free of `mpv_audio_kit` types lets the engine,
/// snapshots, and tests run without loading libmpv.
abstract interface class MpvPlayer {
  /// Normalized state changes.
  Stream<MpvPlayerSnapshot> get snapshots;

  /// Latest normalized state.
  MpvPlayerSnapshot get currentSnapshot;

  /// Replaces the queue and parks it at [initialIndex] / [startAt].
  Future<void> openAll(
    List<AudioSourceItem> items, {
    int initialIndex = 0,
    Duration startAt = Duration.zero,
  });

  /// Loads a single item atomically (single loadfile replace), avoiding
  /// stop/seek/open-playlist churn for common single-track transitions.
  Future<void> openItemAtomic(
    AudioSourceItem item, {
    Duration startAt = Duration.zero,
    bool play = true,
  });

  /// Jumps to the entry at [index] within the currently loaded queue.
  Future<void> jump(int index);

  /// Clears the queue and unloads the current file.
  Future<void> clearQueue();

  /// Resumes playback.
  Future<void> play();

  /// Pauses playback.
  Future<void> pause();

  /// Seeks to [position].
  Future<void> seek(Duration position);

  /// Replaces the DSP rack and playback speed.
  Future<void> applyEffects(
    List<MpvEffect> effects, {
    double playbackSpeed = 1,
  });

  /// Selects an output device, or automatic routing when null.
  Future<void> setAudioDevice(String? deviceId);

  /// Current output devices reported by the backend (`auto`, `pipewire/...`, etc.).
  List<AudioOutputDevice> get availableAudioDevices => const [];

  /// Enables or disables exclusive / hog audio output mode where supported.
  Future<void> setExclusiveMode(bool enabled) async {}

  /// Sets the soft volume in percent (`100` is unattenuated), from 0 to 1000.
  Future<void> setVolume(double volume);

  /// Releases native resources.
  Future<void> dispose();
}
