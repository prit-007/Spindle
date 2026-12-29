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
    Map<String, double>? artistAffinity,
    Map<String, double>? albumAffinity,
    Map<String, double>? genreAffinity,
    Map<String, double>? trackAffinity,
    List<double>? recentPositiveCentroid,
    List<double>? recentNegativeCentroid,
    this.trainedEventCount = 0,
    this.explorationAlpha = 0.15,
  }) : _userTaste = List<double>.of(userTaste ?? List<double>.filled(16, 0.0)),
       _contextMatrix = List<double>.of(
         contextMatrix ?? List<double>.filled(8 * 16, 0.0),
       ),
       _invCovDiag = List<double>.of(
         invCovDiag ?? List<double>.filled(16, 1.0),
       ),
       _artistAffinity = Map<String, double>.of(artistAffinity ?? const {}),
       _albumAffinity = Map<String, double>.of(albumAffinity ?? const {}),
       _genreAffinity = Map<String, double>.of(genreAffinity ?? const {}),
       _trackAffinity = Map<String, double>.of(trackAffinity ?? const {}),
       _recentPositiveCentroid = List<double>.of(
         recentPositiveCentroid ?? List<double>.filled(16, 0.0),
       ),
       _recentNegativeCentroid = List<double>.of(
         recentNegativeCentroid ?? List<double>.filled(16, 0.0),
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
    artistAffinity: _decodeAffinityMap(json['artistAffinity']),
    albumAffinity: _decodeAffinityMap(json['albumAffinity']),
    genreAffinity: _decodeAffinityMap(json['genreAffinity']),
    trackAffinity: _decodeAffinityMap(json['trackAffinity']),
    recentPositiveCentroid: _decodeVector(json['recentPositiveCentroid']),
    recentNegativeCentroid: _decodeVector(json['recentNegativeCentroid']),
    trainedEventCount: (json['trainedEventCount'] as num).toInt(),
    explorationAlpha: (json['explorationAlpha'] as num?)?.toDouble() ?? 0.15,
  );

  static Map<String, double> _decodeAffinityMap(Object? raw) {
    if (raw is! Map) return const {};
    return {
      for (final e in raw.entries)
        if (e.key is String && e.value is num)
          e.key as String: (e.value as num).toDouble(),
    };
  }

  static List<double>? _decodeVector(Object? raw) {
    if (raw is! List || raw.length < 16) return null;
    return [for (final e in raw.take(16)) (e as num).toDouble()];
  }

  final List<double> _userTaste;
  final List<double> _contextMatrix; // 8 x 16 row-major
  final List<double> _invCovDiag;
  final Map<String, double> _artistAffinity;
  final Map<String, double> _albumAffinity;
  final Map<String, double> _genreAffinity;
  final Map<String, double> _trackAffinity;
  final List<double> _recentPositiveCentroid;
  final List<double> _recentNegativeCentroid;
  double explorationAlpha;
  int trainedEventCount;

  /// Classifies a listen session into a weighted [InteractionType].
  static InteractionType classifyListenProgress({
    required Duration listened,
    required Duration total,
    required bool completed,
  }) {
    if (completed) return InteractionType.complete;
    final totalMs = total.inMilliseconds;
    final listenedMs = listened.inMilliseconds;
    if (totalMs <= 0) {
      return listenedMs < 20000
          ? InteractionType.skipEarly
          : InteractionType.partial;
    }
    final ratio = listenedMs / totalMs;
    if (ratio >= 0.85) return InteractionType.complete;
    if (ratio >= 0.80) return InteractionType.partial; // neutral outro skip
    if (listenedMs < 20000 || ratio < 0.20) return InteractionType.skipEarly;
    return InteractionType.skipMid;
  }

  void reset() {
    _userTaste.fillRange(0, _userTaste.length, 0.0);
    _contextMatrix.fillRange(0, _contextMatrix.length, 0.0);
    _invCovDiag.fillRange(0, _invCovDiag.length, 1.0);
    _artistAffinity.clear();
    _albumAffinity.clear();
    _genreAffinity.clear();
    _trackAffinity.clear();
    _recentPositiveCentroid.fillRange(0, 16, 0.0);
    _recentNegativeCentroid.fillRange(0, 16, 0.0);
    trainedEventCount = 0;
  }

  /// Fast-learning hybrid update: updates entity posteriors (artist, album,
  /// genre, track), rolling session momentum centroids, and the 16D LinUCB
  /// model with an adaptive early learning rate.
  void recordTrackFeedback({
    required InteractionEvent event,
    required List<double> embedding,
    String? artist,
    String? album,
    String? genre,
  }) {
    final adaptiveLr = trainedEventCount < 25 ? 0.22 : 0.10;
    recordInteraction(event, embedding, learningRate: adaptiveLr);

    final delta = event.reward;
    if (event.trackId.isNotEmpty) {
      _bumpEntity(_trackAffinity, event.trackId, delta, maxAbs: 4.0);
    }
    final normArtist = _normKey(artist);
    if (normArtist != null && normArtist != 'unknown artist') {
      _bumpEntity(_artistAffinity, normArtist, delta * 0.85, maxAbs: 4.0);
    }
    final normAlbum = _normKey(album);
    if (normAlbum != null && normAlbum != 'unknown album') {
      _bumpEntity(_albumAffinity, normAlbum, delta * 0.7, maxAbs: 3.0);
    }
    final normGenre = _normKey(genre);
    if (normGenre != null) {
      _bumpEntity(_genreAffinity, normGenre, delta * 0.65, maxAbs: 3.0);
    }

    if (embedding.length >= 16) {
      if (delta > 0.4) {
        for (var i = 0; i < 16; i++) {
          _recentPositiveCentroid[i] =
              _recentPositiveCentroid[i] * 0.65 + embedding[i] * 0.35;
        }
      } else if (delta <= -0.8) {
        for (var i = 0; i < 16; i++) {
          _recentNegativeCentroid[i] =
              _recentNegativeCentroid[i] * 0.55 + embedding[i] * 0.45;
        }
      }
    }
  }

  /// Unified YTM-grade score combining 16D LinUCB contextual affinity,
  /// fast entity posteriors (artist/album/genre/track), and live session
  /// momentum (boosts near-term positive vibe, repels recently skipped vibe).
  double scoreTrack({
    required String trackId,
    required List<double> embedding,
    required AiContext ctx,
    String? artist,
    String? album,
    String? genre,
    bool includeExploration = true,
  }) {
    final base = predictAffinity(
      embedding,
      ctx,
      includeExploration: includeExploration,
    );
    var entityBoost = 0.0;
    entityBoost += (_trackAffinity[trackId] ?? 0.0) * 0.25;
    final normArtist = _normKey(artist);
    if (normArtist != null) {
      entityBoost += (_artistAffinity[normArtist] ?? 0.0) * 0.30;
    }
    final normAlbum = _normKey(album);
    if (normAlbum != null) {
      entityBoost += (_albumAffinity[normAlbum] ?? 0.0) * 0.15;
    }
    final normGenre = _normKey(genre);
    if (normGenre != null) {
      entityBoost += (_genreAffinity[normGenre] ?? 0.0) * 0.20;
    }

    var momentum = 0.0;
    if (embedding.length >= 16) {
      final posSim = _cosine(embedding, _recentPositiveCentroid);
      final negSim = _cosine(embedding, _recentNegativeCentroid);
      momentum = posSim * 0.55 - negSim * 0.70;
    }

    return (base + entityBoost + momentum).clamp(0.0, 4.0);
  }

  static String? _normKey(String? raw) {
    if (raw == null) return null;
    final trimmed = raw.trim().toLowerCase();
    return trimmed.isEmpty ? null : trimmed;
  }

  static void _bumpEntity(
    Map<String, double> map,
    String key,
    double delta, {
    required double maxAbs,
  }) {
    final next = ((map[key] ?? 0.0) * 0.92 + delta).clamp(-maxAbs, maxAbs);
    map[key] = next;
    if (map.length > 240) {
      final lowest = map.entries.reduce(
        (a, b) => a.value.abs() < b.value.abs() ? a : b,
      );
      map.remove(lowest.key);
    }
  }

  static double _cosine(List<double> a, List<double> b) {
    var dot = 0.0;
    var normA = 0.0;
    var normB = 0.0;
    for (var i = 0; i < 16; i++) {
      dot += a[i] * b[i];
      normA += a[i] * a[i];
      normB += b[i] * b[i];
    }
    final denom = math.sqrt(normA) * math.sqrt(normB);
    if (denom <= 1e-8) return 0.0;
    return (dot / denom).clamp(-1.0, 1.0);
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
      _invCovDiag[i] = (_invCovDiag[i] / (1.0 + _invCovDiag[i] * v * v)).clamp(
        0.05,
        1.0,
      );
    }
    trainedEventCount++;
  }

  /// Bootstraps user taste from historical plays, likes, and playlists so a
  /// fresh install is not cold-started at zero.
  void warmStartFromHistory(
    Iterable<
      ({
        List<double> embedding,
        int hourOfDay,
        int dayOfWeek,
        bool completed,
        bool isLiked,
        bool inPlaylist,
      })
    >
    samples, {
    bool force = false,
  }) {
    if (trainedEventCount > 0 && !force) return;
    for (final sample in samples) {
      if (sample.embedding.length < 16) continue;
      final type = sample.isLiked
          ? InteractionType.like
          : sample.inPlaylist
          ? InteractionType.playlistAdd
          : sample.completed
          ? InteractionType.complete
          : InteractionType.partial;
      recordInteraction(
        InteractionEvent(
          trackId: '',
          type: type,
          hourOfDay: sample.hourOfDay,
          dayOfWeek: sample.dayOfWeek,
        ),
        sample.embedding,
        learningRate: 0.05,
      );
    }
  }

  /// Applies exponential time decay (default 30-day half-life) so taste weights
  /// adapt as listening habits evolve and stale items regain exploration bonus.
  void applyTimeDecay({required Duration elapsed, double halfLifeDays = 30.0}) {
    if (elapsed <= Duration.zero || halfLifeDays <= 0) return;
    final days = elapsed.inMilliseconds / Duration.millisecondsPerDay;
    final factor = math
        .pow(0.5, days / halfLifeDays)
        .toDouble()
        .clamp(0.1, 1.0);
    for (var i = 0; i < 16; i++) {
      _userTaste[i] *= factor;
      for (var c = 0; c < 8; c++) {
        _contextMatrix[c * 16 + i] *= factor;
      }
      _invCovDiag[i] = (1.0 - (1.0 - _invCovDiag[i]) * factor).clamp(0.05, 1.0);
      _recentPositiveCentroid[i] *= factor;
      _recentNegativeCentroid[i] *= factor;
    }
    for (final map in [
      _artistAffinity,
      _albumAffinity,
      _genreAffinity,
      _trackAffinity,
    ]) {
      for (final key in map.keys.toList()) {
        map[key] = map[key]! * factor;
      }
    }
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
    'artistAffinity': _artistAffinity,
    'albumAffinity': _albumAffinity,
    'genreAffinity': _genreAffinity,
    'trackAffinity': _trackAffinity,
    'recentPositiveCentroid': _recentPositiveCentroid,
    'recentNegativeCentroid': _recentNegativeCentroid,
    'trainedEventCount': trainedEventCount,
    'explorationAlpha': explorationAlpha,
  };
}
