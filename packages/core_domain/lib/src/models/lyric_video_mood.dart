/// Per-track "Director's Cut" mood preset for the kinetic lyric video stage.
enum LyricVideoMood {
  cinemaEditorial('Cinema Editorial'),
  monsoonBallad('Monsoon Ballad'),
  midnightArchive('Midnight Archive'),
  kineticCut('Kinetic Cut');

  const LyricVideoMood(this.label);

  final String label;
}

/// Pure-Dart visual & pacing parameters for a [LyricVideoMood].
final class LyricVideoMoodSpec {
  const LyricVideoMoodSpec({
    required this.mood,
    required this.entranceDurationMs,
    required this.grainOpacity,
    required this.scalePunch,
    required this.microDriftPx,
    required this.italicSerif,
    required this.quietLowercase,
  });

  final LyricVideoMood mood;
  final int entranceDurationMs;
  final double grainOpacity;
  final double scalePunch;
  final double microDriftPx;
  final bool italicSerif;
  final bool quietLowercase;

  static const LyricVideoMoodSpec cinemaEditorial = LyricVideoMoodSpec(
    mood: LyricVideoMood.cinemaEditorial,
    entranceDurationMs: 220,
    grainOpacity: 0.035,
    scalePunch: 1.0,
    microDriftPx: 8.0,
    italicSerif: false,
    quietLowercase: false,
  );

  static const LyricVideoMoodSpec monsoonBallad = LyricVideoMoodSpec(
    mood: LyricVideoMood.monsoonBallad,
    entranceDurationMs: 520,
    grainOpacity: 0.038,
    scalePunch: 1.0,
    microDriftPx: 10.0,
    italicSerif: true,
    quietLowercase: false,
  );

  static const LyricVideoMoodSpec midnightArchive = LyricVideoMoodSpec(
    mood: LyricVideoMood.midnightArchive,
    entranceDurationMs: 380,
    grainOpacity: 0.050,
    scalePunch: 1.0,
    microDriftPx: 6.0,
    italicSerif: false,
    quietLowercase: true,
  );

  static const LyricVideoMoodSpec kineticCut = LyricVideoMoodSpec(
    mood: LyricVideoMood.kineticCut,
    entranceDurationMs: 130,
    grainOpacity: 0.030,
    scalePunch: 1.015,
    microDriftPx: 7.0,
    italicSerif: false,
    quietLowercase: false,
  );

  static LyricVideoMoodSpec forMood(LyricVideoMood mood) => switch (mood) {
    LyricVideoMood.cinemaEditorial => cinemaEditorial,
    LyricVideoMood.monsoonBallad => monsoonBallad,
    LyricVideoMood.midnightArchive => midnightArchive,
    LyricVideoMood.kineticCut => kineticCut,
  };

  /// Selects an appropriate [LyricVideoMoodSpec] from acoustic track metrics.
  static LyricVideoMoodSpec selectForTrack({
    double? bpm,
    double? rmsEnergy,
    double? spectralCentroid,
  }) {
    final tempo = bpm ?? 100.0;
    final energy = rmsEnergy ?? 0.5;
    final brightness = spectralCentroid ?? 0.5;

    if (tempo >= 122.0 || (energy >= 0.72 && tempo >= 108.0)) {
      return kineticCut;
    }
    if (energy <= 0.28 || (tempo <= 82.0 && brightness <= 0.35)) {
      return midnightArchive;
    }
    if (tempo <= 92.0 || energy <= 0.45) {
      return monsoonBallad;
    }
    return cinemaEditorial;
  }
}
