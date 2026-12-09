import 'track.dart';

/// Queue repeat behaviour.
enum RepeatMode {
  /// Stop at the end.
  off,

  /// Wrap around at the end.
  all,

  /// Repeat the current track on automatic advance.
  one,
}

/// Immutable view of the queue in playback order.
final class QueueSnapshot {
  /// Creates a queue snapshot.
  const QueueSnapshot({
    required this.tracks,
    required this.currentIndex,
    required this.repeatMode,
    required this.shuffleEnabled,
  });

  /// Tracks in playback order.
  final List<Track> tracks;

  /// Current position in [tracks], or -1 when empty.
  final int currentIndex;

  /// Repeat behaviour.
  final RepeatMode repeatMode;

  /// Whether shuffle is enabled.
  final bool shuffleEnabled;

  /// Whether the queue has no tracks.
  bool get isEmpty => tracks.isEmpty;

  /// Number of tracks.
  int get length => tracks.length;

  /// Current track, when any.
  Track? get currentTrack => currentIndex >= 0 && currentIndex < tracks.length
      ? tracks[currentIndex]
      : null;

  /// Whether [advance] can move forward (manual or automatic).
  bool get hasNext =>
      tracks.isNotEmpty &&
      (currentIndex < tracks.length - 1 || repeatMode == RepeatMode.all);

  /// Whether [previous] can move backward.
  bool get hasPrevious =>
      tracks.isNotEmpty && (currentIndex > 0 || repeatMode == RepeatMode.all);

  @override
  String toString() =>
      'QueueSnapshot(len: $length, index: $currentIndex, '
      'repeat: $repeatMode, shuffle: $shuffleEnabled)';
}
