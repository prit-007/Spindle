import 'package:core_domain/core_domain.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';

/// A [ValueNotifier] that projects the live playhead between coarse engine
/// ticks so clocks and `CustomPainter(repaint:)` consumers update at display
/// refresh without rebuilding shared playback state.
///
/// Feed it with engine snapshots via [sync]; it owns a [Ticker] that advances
/// the value on every frame while playing and **stops immediately** when paused
/// so a stopped clock never drifts. It never touches `PlayerController`, so
/// listening to it cannot trigger a full controller rebuild.
///
/// The interpolation itself is the pure
/// [PlaybackProgressInterpolator] in `core_domain`; this class only adds the
/// Flutter ticker plumbing.
class SmoothedProgress extends ValueNotifier<Duration> {
  /// Creates a smoothed progress bound to [vsync].
  SmoothedProgress({
    required TickerProvider vsync,
    Duration initial = Duration.zero,
    this.widthPx = 800,
  }) : clockListenable = ValueNotifier<Duration>(initial),
       super(initial) {
    _ticker = vsync.createTicker(_onTick);
  }

  late final Ticker _ticker;
  Duration _anchor = Duration.zero;
  Duration _duration = Duration.zero;
  double _speed = 1.0;
  bool _isPlaying = false;
  Duration _anchorTickerElapsed = Duration.zero;
  Duration _lastTickerElapsed = Duration.zero;

  /// 0.0-1.0 progress suitable for repaint-only waveform consumers.
  final ValueNotifier<double> fractionListenable = ValueNotifier<double>(0);

  /// Throttled position notifier for text clocks and crossfade pills.
  ///
  /// Updates immediately on [sync] and otherwise at most once per
  /// [adaptiveClockIntervalMs] (clamped 50–500 ms) or when the whole second
  /// rolls over, avoiding 90–120 Hz widget rebuilds for `00:00` text.
  final ValueNotifier<Duration> clockListenable;

  int _clockIntervalMs = 250;

  /// Layout width in pixels used to compute [adaptiveClockIntervalMs].
  final int widthPx;
  Duration _lastClockElapsed = Duration.zero;
  bool _forceClockUpdate = true;

  /// Computes the adaptive clock step interval in milliseconds, scaled to how
  /// fast the playhead crosses pixels and clamped to `[50, 500]`.
  static int adaptiveClockIntervalMs({
    required Duration duration,
    required int widthPx,
    required double speed,
  }) {
    final durationMs = duration.inMilliseconds;
    if (durationMs <= 0 || widthPx <= 0) return 250;
    final safeSpeed = (!speed.isFinite || speed < 0.02) ? 1.0 : speed;
    final step = (durationMs / widthPx / safeSpeed).ceil();
    return step.clamp(50, 500);
  }

  /// Display-latency presentation lead added while playing so word-level
  /// karaoke highlights land visually on the beat.
  static const Duration presentationLead = Duration(milliseconds: 24);

  /// Whether the internal ticker is currently driving interpolation.
  bool get isAnimating => _ticker.isActive;

  /// Current position compensated for display latency while playing.
  Duration get compensatedPosition {
    if (!_isPlaying) return value;
    final safeSpeed = (!_speed.isFinite || _speed < 0.02) ? 1.0 : _speed;
    final leadMs = (presentationLead.inMilliseconds * safeSpeed).round();
    final compensated = value + Duration(milliseconds: leadMs);
    if (_duration > Duration.zero && compensated > _duration) {
      return _duration;
    }
    return compensated < Duration.zero ? Duration.zero : compensated;
  }

  /// Re-anchors interpolation to a fresh engine [position].
  ///
  /// While [isPlaying] the ticker runs and projects forward from [position];
  /// otherwise the ticker stops and the value snaps to [position].
  void sync({
    required Duration position,
    required Duration duration,
    required double speed,
    required bool isPlaying,
  }) {
    _anchor = position;
    _duration = duration;
    _speed = speed;
    _isPlaying = isPlaying;
    _anchorTickerElapsed = _lastTickerElapsed;
    _clockIntervalMs = adaptiveClockIntervalMs(
      duration: duration,
      widthPx: widthPx,
      speed: speed,
    );
    _forceClockUpdate = true;

    if (!isPlaying) {
      if (_ticker.isActive) {
        _ticker.stop();
      }
      _setValue(position);
      return;
    }

    _setValue(position);
    if (!_ticker.isActive) {
      _lastTickerElapsed = Duration.zero;
      _anchorTickerElapsed = Duration.zero;
      _ticker.start();
    }
  }

  void _onTick(Duration elapsed) {
    _lastTickerElapsed = elapsed;
    _project(elapsed - _anchorTickerElapsed);
  }

  void _project(Duration elapsedSinceAnchor) {
    if (!_isPlaying) {
      return;
    }
    final projected = PlaybackProgressInterpolator.project(
      anchorPosition: _anchor,
      elapsedSinceAnchor: elapsedSinceAnchor,
      speed: _speed,
      duration: _duration,
      isPlaying: true,
    );
    _setValue(projected, elapsedSinceAnchor: elapsedSinceAnchor);
  }

  void _setValue(Duration position, {Duration? elapsedSinceAnchor}) {
    value = position;
    final totalMs = _duration.inMicroseconds;
    fractionListenable.value = totalMs <= 0
        ? 0.0
        : (position.inMicroseconds / totalMs).clamp(0.0, 1.0);

    final elapsedMs = elapsedSinceAnchor?.inMilliseconds ?? 0;
    final lastMs = _lastClockElapsed.inMilliseconds;
    final secondChanged = position.inSeconds != clockListenable.value.inSeconds;
    if (_forceClockUpdate ||
        secondChanged ||
        (elapsedMs - lastMs).abs() >= _clockIntervalMs) {
      _forceClockUpdate = false;
      _lastClockElapsed = elapsedSinceAnchor ?? Duration.zero;
      clockListenable.value = position;
    }
  }

  /// Drives a projection step directly, bypassing the ticker (tests only).
  @visibleForTesting
  void projectElapsedForTest(Duration elapsedSinceAnchor) =>
      _project(elapsedSinceAnchor);

  @override
  void dispose() {
    _ticker.dispose();
    fractionListenable.dispose();
    clockListenable.dispose();
    super.dispose();
  }
}
