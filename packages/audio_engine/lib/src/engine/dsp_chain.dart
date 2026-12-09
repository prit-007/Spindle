import 'package:core_domain/core_domain.dart';

import 'mpv_player.dart';

/// Immutable, engine-agnostic representation of a DSP profile.
final class DspChain {
  const DspChain({this.effects = const [], this.playbackSpeed = 1});

  /// Converts a domain [DspProfile] into native-agnostic effect stages.
  factory DspChain.fromProfile(DspProfile profile) {
    if (profile.bitPerfect) {
      return const DspChain(effects: [], playbackSpeed: 1);
    }
    return DspChain(
      effects: [
        for (final band in profile.eqBands)
          MpvEqEffect(
            frequencyHz: band.frequencyHz,
            gainDb: band.gainDb,
            q: band.q,
          ),
        if (profile.silenceTrimmer)
          const MpvRawEffect(
            'silenceremove=start_periods=1:stop_periods=-1:detection=peak',
          ),
        if (profile.loudnessNormalization) const MpvLoudnormEffect(),
        if (profile.limiter) const MpvLimiterEffect(),
      ],
      playbackSpeed: profile.playbackSpeed,
    );
  }

  /// Ordered signal-path stages.
  final List<MpvEffect> effects;

  /// Playback rate multiplier.
  final double playbackSpeed;
}
