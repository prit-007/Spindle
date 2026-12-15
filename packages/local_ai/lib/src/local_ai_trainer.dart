import 'dart:math' as math;

import 'mood_scorer.dart';

enum InteractionType {
  complete(1.0),
  like(1.5),
  queueAdd(0.8),
  playlistAdd(0.8),
  partial(0.3),
  skipMid(-0.4),
  skipEarly(-1.0),
  dislike(-2.0);

  const InteractionType(this.defaultReward);

  final double defaultReward;
}

final class InteractionEvent {
  const InteractionEvent({
    required this.trackId,
    required this.type,
    required this.hourOfDay,
    required this.dayOfWeek,
    this.moodContext,
    this.rewardOverride,
  });

  final String trackId;
  final InteractionType type;
  final int hourOfDay;
  final int dayOfWeek;
  final MoodFilter? moodContext;
  final double? rewardOverride;

  double get reward => rewardOverride ?? type.defaultReward;
}

final class AiContext {
  const AiContext(this.features);

  factory AiContext.fromHour(
    int hourOfDay, {
    required int dayOfWeek,
    MoodFilter mood = MoodFilter.all,
    double sessionTempoTrend = 0.5,
  }) {
    final angle = 2.0 * math.pi * (hourOfDay % 24) / 24.0;
    final isWeekend = (dayOfWeek == 6 || dayOfWeek == 7) ? 1.0 : 0.0;
    return AiContext([
      math.sin(angle),
      math.cos(angle),
      isWeekend,
      mood == MoodFilter.focus ? 1.0 : 0.0,
      mood == MoodFilter.chill ? 1.0 : 0.0,
      mood == MoodFilter.energy ? 1.0 : 0.0,
      mood == MoodFilter.lateNight ? 1.0 : 0.0,
      sessionTempoTrend.clamp(0.0, 1.0),
    ]);
  }

  final List<double> features;
}

/// Stage 2: Online Two-Tower Taste & LinUCB Contextual Bandit Trainer.
final class LocalAiTrainer {
  LocalAiTrainer({
    List<double>? userTaste,
    List<double>? contextMatrix,
    List<double>? invCovDiag,
    this.trainedEventCount = 0,
    this.explorationAlpha = 0.15,
  })  : _userTaste = List<double>.of(userTaste ?? List<double>.filled(16, 0.0)),
        _contextMatrix = List<double>.of(
          contextMatrix ?? List<double>.filled(8 * 16, 0.0),
        ),
        _invCovDiag = List<double>.of(
          invCovDiag ?? List<double>.filled(16, 1.0),
        );

  factory LocalAiTrainer.fromJson(Map<String, dynamic> json) => LocalAiTrainer(
        userTaste: (json['userTaste'] as List<dynamic>)
            .map((e) => (e as num).toDouble())
            .toList(),
        contextMatrix: (json['contextMatrix'] as List<dynamic>)
            .map((e) => (e as num).toDouble())
            .toList(),
        invCovDiag: (json['invCovDiag'] as List<dynamic>)
            .map((e) => (e as num).toDouble())
            .toList(),
        trainedEventCount: (json['trainedEventCount'] as num).toInt(),
      );

  final List<double> _userTaste;
  final List<double> _contextMatrix; // 8 x 16 row-major
  final List<double> _invCovDiag;
  final double explorationAlpha;
  int trainedEventCount;

  void reset() {
    _userTaste.fillRange(0, _userTaste.length, 0.0);
    _contextMatrix.fillRange(0, _contextMatrix.length, 0.0);
    _invCovDiag.fillRange(0, _invCovDiag.length, 1.0);
    trainedEventCount = 0;
  }

  void recordInteraction(
    InteractionEvent event,
    List<double> trackEmbedding, {
    double learningRate = 0.08,
  }) {
    if (trackEmbedding.length < 16) return;
    final ctx = AiContext.fromHour(
      event.hourOfDay,
      dayOfWeek: event.dayOfWeek,
      mood: event.moodContext ?? MoodFilter.all,
    );
    final rawPred = _rawLogit(trackEmbedding, ctx);
    final prob = 1.0 / (1.0 + math.exp(-rawPred.clamp(-12.0, 12.0)));
    final target = ((event.reward + 1.5) / 3.0).clamp(0.0, 1.0);
    final err = target - prob;

    for (var i = 0; i < 16; i++) {
      final v = trackEmbedding[i];
      _userTaste[i] = _userTaste[i] * 0.995 + learningRate * err * v;
      for (var c = 0; c < 8; c++) {
        final idx = c * 16 + i;
        _contextMatrix[idx] =
            _contextMatrix[idx] * 0.995 +
            (learningRate * 0.5) * err * ctx.features[c] * v;
      }
      // Sherman-Morrison diagonal precision update for LinUCB exploration bonus.
      _invCovDiag[i] = (_invCovDiag[i] / (1.0 + _invCovDiag[i] * v * v))
          .clamp(0.05, 1.0);
    }
    trainedEventCount++;
  }

  double predictAffinity(
    List<double> trackEmbedding,
    AiContext ctx, {
    bool includeExploration = true,
  }) {
    if (trackEmbedding.length < 16) return 0.5;
    final logit = _rawLogit(trackEmbedding, ctx);
    final base = 1.0 / (1.0 + math.exp(-logit.clamp(-12.0, 12.0)));
    if (!includeExploration) return base;

    var uncertainty = 0.0;
    for (var i = 0; i < 16; i++) {
      final v = trackEmbedding[i];
      uncertainty += v * v * _invCovDiag[i];
    }
    return (base + explorationAlpha * math.sqrt(uncertainty)).clamp(0.0, 1.5);
  }

  double _rawLogit(List<double> v, AiContext ctx) {
    var sum = 0.0;
    for (var i = 0; i < 16; i++) {
      var ctxTerm = 0.0;
      for (var c = 0; c < 8; c++) {
        ctxTerm += ctx.features[c] * _contextMatrix[c * 16 + i];
      }
      sum += (_userTaste[i] + ctxTerm) * v[i];
    }
    return sum;
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'userTaste': _userTaste,
        'contextMatrix': _contextMatrix,
        'invCovDiag': _invCovDiag,
        'trainedEventCount': trainedEventCount,
      };
}
