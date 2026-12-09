import 'package:core_domain/core_domain.dart';

/// A queue checkpoint that survives process death.
final class PersistedQueue {
  /// Creates a persisted queue checkpoint.
  const PersistedQueue({
    required this.tracks,
    required this.activeIndex,
    required this.position,
    this.shuffleEnabled = false,
    this.repeatMode = RepeatMode.off,
  });

  /// Tracks in playback order.
  final List<Track> tracks;

  /// Index of the active track.
  final int activeIndex;

  /// Playback position within the active track.
  final Duration position;

  /// Whether shuffle was enabled.
  final bool shuffleEnabled;

  /// Active repeat mode.
  final RepeatMode repeatMode;
}

/// Persistence boundary for queue checkpoints.
abstract interface class QueueRepository {
  /// Load the last checkpoint, or null when none exists.
  Future<PersistedQueue?> read();

  /// Persist [queue], replacing the previous checkpoint atomically.
  Future<void> write(PersistedQueue queue);

  /// Remove the checkpoint.
  Future<void> clear();
}
