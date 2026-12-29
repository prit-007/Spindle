import 'dart:math' as math;

import 'package:flutter/widgets.dart';

/// Analytical underdamped spring curve ported from Metrolist's
/// `LyricsScrollAnimation.kt` (`LyPlusSpring`) for elastic lyrics settle
/// ripples without rigid block motion.
final class LyPlusSpring {
  LyPlusSpring({this.peakMs = 260.0, this.zeta = 0.68, this.settleRatio = 1.5})
    : tailMs = peakMs * settleRatio,
      totalMs = peakMs + peakMs * settleRatio {
    final peakS = peakMs / 1000.0;
    final omegaD = math.pi / peakS;
    final omega0 = omegaD / math.sqrt(1.0 - zeta * zeta);
    final decayRate = zeta * omega0;
    const dt = 1.0 / 120.0;
    var pv = 1.0;
    var t = 0.0;
    while (t <= peakS) {
      pv =
          1.0 -
          math.exp(-decayRate * t) *
              (math.cos(omegaD * t) +
                  (decayRate / omegaD) * math.sin(omegaD * t));
      t += dt;
    }
    _peakValue = pv;
  }

  final double peakMs;
  final double zeta;
  final double settleRatio;
  final double tailMs;
  final double totalMs;
  late final double _peakValue;

  /// Evaluates the spring at normalized progress `u` (`0.0..1.0`).
  double evaluateNormalized(double u) {
    final tMs = u.clamp(0.0, 1.0) * totalMs;
    if (tMs <= 0.0) return 0.0;
    if (tMs >= totalMs) return 1.0;
    if (tMs < peakMs) {
      return _peakValue * StudioMotion.fastEffectsCurve.transform(tMs / peakMs);
    }
    final tailU = (tMs - peakMs) / tailMs;
    return 1.0 + (_peakValue - 1.0) * 0.5 * (1.0 + math.cos(math.pi * tailU));
  }
}

/// Unified Metrolist-inspired expressive spring and split-phase motion tokens.
///
/// Sharing these physics specs across the bounds-morphing player sheet,
/// staggered lyrics scroll, and tactile controls gives every surface a single
/// cohesive physical feel.
abstract final class StudioMotion {
  /// Default analytical `LyPlusSpring` instance for lyrics line stagger.
  static final LyPlusSpring lyPlusSpring = LyPlusSpring();

  /// Expressive damped spring for expanding/collapsing the full-screen player
  /// directly from the MiniPlayer bounds.
  static const SpringDescription playerSheetSpring = SpringDescription(
    mass: 1.0,
    stiffness: 360.0,
    damping: 34.0,
  );

  /// Damped spring for staggered lyrics settle ripples (`LyPlusSpring`).
  static const SpringDescription lyricsSpring = SpringDescription(
    mass: 1.0,
    stiffness: 280.0,
    damping: 28.0,
  );

  /// Metrolist fast-effects cubic curve used for lyric stagger & morphs.
  static const Curve fastEffectsCurve = Cubic(0.41, 0.0, 0.12, 0.99);

  /// Collapsed MiniPlayer content opacity during a bounds-morph (`0.0 -> 0.5`).
  static double splitCollapsedOpacity(double t) =>
      (1.0 - (t.clamp(0.0, 1.0) / 0.5)).clamp(0.0, 1.0);

  /// Expanded NowPlayingView content opacity during a bounds-morph (`0.45 -> 1.0`).
  static double splitExpandedOpacity(double t) =>
      ((t.clamp(0.0, 1.0) - 0.45) / 0.55).clamp(0.0, 1.0);

  /// Computes staggered normalized settle progress for a lyric line at
  /// [distanceFromActive] (`0..maxStaggerSteps`).
  static double staggeredLyricProgress(
    double baseProgress, {
    required int distanceFromActive,
    int maxStaggerSteps = 12,
  }) {
    final clampedDist = distanceFromActive.abs().clamp(0, maxStaggerSteps);
    final delay = (clampedDist / maxStaggerSteps) * 0.38;
    final localT = ((baseProgress - delay) / (1.0 - delay)).clamp(0.0, 1.0);
    return lyPlusSpring.evaluateNormalized(localT);
  }
}
