import 'dart:async';

import 'package:flutter/foundation.dart';

/// Shared scrub-preview state for the now-playing surface.
///
/// A seekbar publishes the finger position here while it is being dragged, so
/// lyrics highlighting and the time clocks can render at display refresh via a
/// repaint-only listener. On release the seekbar [commit]s the final position
/// (to seek the engine); on cancel it clears so consumers fall back to the live
/// playback position.
///
/// This is a `ValueNotifier` rather than a controller broadcast so painters can
/// subscribe through `CustomPainter(repaint: preview)` — a pure repaint with no
/// widget rebuild — keeping the 90 fps frame budget intact.
class PlaybackSeekPreview extends ValueNotifier<Duration?> {
  /// Creates a preview, idle by default.
  PlaybackSeekPreview([
    super.initial,
    this.holdTimeout = const Duration(milliseconds: 600),
  ]);

  /// Maximum time [hold] keeps a released seek position before auto-releasing
  /// if the audio engine hasn't reported the new position yet.
  final Duration holdTimeout;

  bool _held = false;
  Timer? _holdTimer;

  /// Whether a scrub is currently in progress.
  bool get isScrubbing => value != null;

  /// Whether the preview is held waiting for playback to catch up after seek.
  bool get isHeld => _held;

  /// Starts a scrub at [position].
  void begin(Duration position) {
    _holdTimer?.cancel();
    _held = false;
    value = _clamp(position);
  }

  /// Updates the scrub position; ignored when no scrub is active.
  void update(Duration position) {
    if (value == null || _held) {
      return;
    }
    value = _clamp(position);
  }

  /// Holds [position] after scrub release until playback reports it reached
  /// or [holdTimeout] elapses. Prevents a one-frame snap-back to stale
  /// pre-seek position.
  void hold(Duration position) {
    _holdTimer?.cancel();
    _held = true;
    value = _clamp(position);
    _holdTimer = Timer(holdTimeout, () {
      _held = false;
      value = null;
    });
  }

  /// Clears a held preview once playback is within tolerance of the target.
  ///
  /// Proximity (not direction) is used so backward seeks also resolve only
  /// after the engine actually reports the new position.
  void resolveIfReached(Duration playbackPosition) {
    if (!_held || value == null) return;
    final diff = (playbackPosition - value!).inMilliseconds.abs();
    if (diff <= 500) {
      _holdTimer?.cancel();
      _held = false;
      value = null;
    }
  }

  /// Ends the scrub, returning the final position (or null if none) and
  /// clearing the preview so consumers revert to live playback.
  Duration? commit() {
    _holdTimer?.cancel();
    final finalPosition = value;
    _held = false;
    value = null;
    return finalPosition;
  }

  /// Ends the scrub without a commit, clearing the preview.
  void cancel() {
    _holdTimer?.cancel();
    _held = false;
    value = null;
  }

  @override
  void dispose() {
    _holdTimer?.cancel();
    super.dispose();
  }

  static Duration _clamp(Duration position) =>
      position.isNegative ? Duration.zero : position;
}
