import '../models/playback.dart';
import '../models/queue.dart';

/// Abstract playback engine consumed by the UI and platform shell.
abstract interface class AudioEngine {
  /// Observable playback state.
  Stream<PlaybackSnapshot> get stateStream;

  /// Latest known state.
  PlaybackSnapshot get currentState;

  /// Replace the queue and begin at [initialIndex] / [startAt].
  Future<void> loadQueue(
    List<AudioSourceItem> items, {
    int initialIndex = 0,
    Duration startAt = Duration.zero,
  });

  /// Resume playback.
  Future<void> play();

  /// Pause playback.
  Future<void> pause();

  /// Stop playback and release the current track.
  Future<void> stop();

  /// Skip to the next track in the queue.
  ///
  /// [automatic] mirrors [QueueController.advance]'s behavior: when true and
  /// [repeatMode] is [RepeatMode.one], replays the current track context.
  /// [repeatMode] controls wrap/end behavior.
  Future<void> skipToNext({
    bool automatic = true,
    RepeatMode repeatMode = RepeatMode.off,
  });

  /// Skip to the previous track in the queue.
  Future<void> skipToPrevious();

  /// Seek to [position].
  Future<void> seek(Duration position);

  /// Apply an EQ / normalization / limiter / crossfade profile.
  Future<void> setDspChain(DspProfile profile);

  /// Select an output device, or system default when null.
  Future<void> setAudioOutputDevice(String? deviceId);

  /// Set the playback volume in percent (`100` is unattenuated), from 0 to 1000.
  Future<void> setVolume(double volume);

  /// Pre-warms the next queued item (e.g. a freshly resolved remote stream
  /// URL) on the standby deck even when crossfade is 0s.
  Future<void> prepareNextSource(AudioSourceItem item);

  /// Release native resources.
  Future<void> dispose();
}
