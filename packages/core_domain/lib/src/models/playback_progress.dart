/// Frame-rate-independent projection of the live playhead.
///
/// `libmpv` reports coarse position ticks (~250 ms). Rendering the raw value
/// makes the seekbar and clocks stair-step. This pure helper interpolates the
/// playhead between ticks so a `Ticker` in the UI layer can repaint at display
/// refresh **without** mutating shared playback state or notifying listeners.
///
/// It performs arithmetic only — no Flutter, no timers — so it is unit-testable
/// under plain Dart and safe inside `core_domain`.
final class PlaybackProgressInterpolator {
  const PlaybackProgressInterpolator._();

  /// Projects the playhead [elapsedSinceAnchor] after [anchorPosition].
  ///
  /// Returns [anchorPosition] unchanged while paused ([isPlaying] is false) so
  /// a stopped clock never drifts. Negative elapsed time is treated as zero and
  /// non-positive [speed] falls back to `1.0`. When [duration] is positive the
  /// result is clamped into `[Duration.zero, duration]`; when it is zero
  /// (unknown) no upper clamp is applied.
  static Duration project({
    required Duration anchorPosition,
    required Duration elapsedSinceAnchor,
    required double speed,
    required Duration duration,
    required bool isPlaying,
  }) {
    if (!isPlaying) {
      return anchorPosition;
    }

    final elapsedMicros = elapsedSinceAnchor.inMicroseconds;
    final safeElapsedMicros = elapsedMicros <= 0 ? 0 : elapsedMicros;
    final rate = speed <= 0 ? 1.0 : speed;

    final projectedMicros =
        anchorPosition.inMicroseconds + (safeElapsedMicros * rate).round();
    var projected = Duration(
      microseconds: projectedMicros < 0 ? 0 : projectedMicros,
    );

    if (duration > Duration.zero && projected > duration) {
      projected = duration;
    }
    return projected;
  }
}
