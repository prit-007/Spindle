import 'dart:math' as math;

enum MoodFilter {
  all('All'),
  focus('Focus'),
  chill('Chill'),
  energy('Energy'),
  acoustic('Acoustic'),
  lateNight('Late Night'),
  gems('Hidden Gems');

  const MoodFilter(this.label);

  final String label;
}

/// Stage 1: Calibrated 6-mood acoustic classifier with online logistic
/// user calibration (`W_user`).
final class MoodScorer {
  MoodScorer({Map<MoodFilter, List<double>>? userWeights}) {
    for (final mood in _scoredMoods) {
      _userWeights[mood] = List<double>.of(
        userWeights?[mood] ?? List<double>.filled(16, 0.0),
      );
    }
  }

  static const _scoredMoods = <MoodFilter>[
    MoodFilter.focus,
    MoodFilter.chill,
    MoodFilter.energy,
    MoodFilter.acoustic,
    MoodFilter.lateNight,
  ];

  // Prior weights over 16D Rust acoustic features:
  // [0:tempo, 1:rms, 2:crest, 3:centroid, 4:rolloff, 5:flux, 6:zcr,
  //  7:subBass, 8:mid, 9:air, 10:onset, 11:vocal, 12..15:priors]
  static const Map<MoodFilter, List<double>> _priors = {
    MoodFilter.focus: [
      -0.2,
      -0.4,
      0.2,
      -0.2,
      0.0,
      -0.9,
      -0.3,
      -0.2,
      0.4,
      0.1,
      -0.6,
      -0.8,
      0,
      0,
      0,
      0,
    ],
    MoodFilter.chill: [
      -0.8,
      -0.7,
      0.3,
      -0.5,
      -0.3,
      -0.5,
      -0.4,
      0.2,
      0.2,
      0.1,
      -0.6,
      0.0,
      0,
      0,
      0,
      0,
    ],
    MoodFilter.energy: [
      1.1,
      1.2,
      -0.2,
      0.5,
      0.4,
      0.9,
      0.4,
      1.0,
      0.2,
      0.3,
      1.0,
      0.2,
      0,
      0,
      0,
      0,
    ],
    MoodFilter.acoustic: [
      -0.3,
      -0.3,
      0.9,
      -0.1,
      0.2,
      -0.3,
      0.2,
      -0.5,
      0.8,
      0.3,
      -0.2,
      0.6,
      0,
      0,
      0,
      0,
    ],
    MoodFilter.lateNight: [
      -0.9,
      -1.0,
      0.2,
      -0.9,
      -0.7,
      -0.6,
      -0.5,
      0.3,
      0.1,
      -0.3,
      -0.7,
      0.0,
      0,
      0,
      0,
      0,
    ],
  };

  final Map<MoodFilter, List<double>> _userWeights = {};

  Map<MoodFilter, double> score(List<double> embedding) {
    final result = <MoodFilter, double>{};
    for (final mood in _scoredMoods) {
      final prior = _priors[mood]!;
      final user = _userWeights[mood]!;
      var logit = 0.0;
      for (var i = 0; i < 16 && i < embedding.length; i++) {
        logit += (prior[i] + user[i]) * embedding[i];
      }
      result[mood] = 1.0 / (1.0 + math.exp(-logit.clamp(-12.0, 12.0)));
    }
    return result;
  }

  void calibrate(
    List<double> embedding,
    MoodFilter mood, {
    required bool positive,
    double learningRate = 0.08,
  }) {
    final user = _userWeights[mood];
    if (user == null) return;
    final current = score(embedding)[mood] ?? 0.5;
    final target = positive ? 1.0 : 0.0;
    final err = target - current;
    for (var i = 0; i < 16 && i < embedding.length; i++) {
      user[i] = (user[i] * 0.99) + learningRate * err * embedding[i];
    }
  }
}
