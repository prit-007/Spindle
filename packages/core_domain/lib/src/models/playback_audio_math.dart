import 'dart:math' as math;

/// Equal-power crossfade gain pair (`cos`/`sin`) preserving constant total
/// acoustic energy across the transition (P2.8).
({double outgoing, double incoming}) playbackCrossfadeGains(double progress) {
  final t = progress.clamp(0.0, 1.0);
  final angle = t * (math.pi / 2.0);
  return (outgoing: math.cos(angle), incoming: math.sin(angle));
}

/// Converts a loudness gain in decibels to a linear multiplier clamped to
/// `[0.0, 2.0]` (P2.9).
double playbackNormalizationGainDb(double gainDb) {
  if (!gainDb.isFinite) return 1.0;
  final linear = math.pow(10.0, gainDb / 20.0).toDouble();
  return linear.clamp(0.0, 2.0);
}

/// Converts a loudness gain in millibels (`10^(gainMb / 2000)`) to a linear
/// multiplier clamped to `[0.0, 2.0]` (P2.9).
double playbackNormalizationGainMb(int gainMb) =>
    playbackNormalizationGainDb(gainMb / 100.0);
