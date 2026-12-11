import 'dart:math' as math;

/// A pure, clock-driven sleep-timer plan.
///
/// Two flavours:
/// * [SleepTimerPlan.timed] fires after a fixed wall-clock duration and applies
///   a logarithmic (perceptual) volume taper across the final [fadeWindow].
/// * [SleepTimerPlan.endOfTrack] never self-elapses; the coordinator pauses on
///   the next track transition instead.
///
/// The plan holds no timers and mutates nothing — callers pass `now` from an
/// injected clock/ticker, which keeps it unit-testable under plain Dart and safe
/// inside `core_domain`. The concrete fade is applied by `audio_engine`; the
/// coordinator performs the pause.
final class SleepTimerPlan {
  /// A fixed-duration plan that fires at `start + duration`.
  SleepTimerPlan.timed(
    DateTime start,
    Duration duration, {
    this.fadeWindow = const Duration(seconds: 15),
  }) : _firesAt = start.add(duration),
       isEndOfTrack = false;

  /// A plan that pauses at the end of the current track.
  SleepTimerPlan.endOfTrack()
    : _firesAt = null,
      isEndOfTrack = true,
      fadeWindow = Duration.zero;

  final DateTime? _firesAt;

  /// Whether this plan pauses on the next track transition rather than a clock.
  final bool isEndOfTrack;

  /// How long the logarithmic fade runs before [firesAt].
  final Duration fadeWindow;

  /// The instant this timed plan fires, or null for [isEndOfTrack].
  DateTime? get firesAt => _firesAt;

  /// Wall-clock time remaining for a timed plan; null for an end-of-track plan.
  Duration? remaining(DateTime now) {
    final end = _firesAt;
    if (end == null) {
      return null;
    }
    final left = end.difference(now);
    return left.isNegative ? Duration.zero : left;
  }

  /// Whether a timed plan has reached its fire time. Always false for
  /// end-of-track plans.
  bool hasElapsed(DateTime now) {
    final left = remaining(now);
    return left != null && left == Duration.zero;
  }

  /// Linear-amplitude volume factor for [now].
  ///
  /// Returns `1.0` outside the fade window, tapers via a −60 dB logarithmic ramp
  /// through the window, and returns `0.0` at/after [firesAt]. End-of-track
  /// plans never attenuate here (the coordinator pauses on transition).
  double volumeFactor(DateTime now) {
    final end = _firesAt;
    if (end == null) {
      return 1.0;
    }
    final left = end.difference(now);
    if (left <= Duration.zero) {
      return 0.0;
    }
    if (fadeWindow <= Duration.zero || left >= fadeWindow) {
      return 1.0;
    }
    final t = left.inMicroseconds / fadeWindow.inMicroseconds; // (0, 1)
    final gainDb = -60.0 * (1.0 - t);
    return math.pow(10.0, gainDb / 20.0).toDouble();
  }
}
