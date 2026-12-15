import '../contracts/embedding_repository.dart';
import '../contracts/play_history_repository.dart';
import '../models/track.dart';

/// Pure-Dart 4-stage Troi-style recommendation pipeline:
/// 1. Seed extraction (artist, genre, year)
/// 2. Candidate gathering (local + optional external feed)
/// 3. Cooldown & already-queued filtering
/// 4. Affinity + play-history scoring & top-N selection
final class RadioRecommender {
  RadioRecommender({
    this.cooldown = const Duration(hours: 2),
    DateTime Function()? now,
  }) : _now = now ?? DateTime.now;

  /// Minimum time before a recently played track can be recommended again.
  final Duration cooldown;
  final DateTime Function() _now;

  /// Produces up to [limit] recommended tracks from [candidates] seeded by [seed].
  Future<List<Track>> recommend({
    required Track seed,
    required List<Track> candidates,
    required Set<String> queuedTrackIds,
    required List<PlayHistoryEntry> recentHistory,
    Set<String> excludedTrackIds = const {},
    Map<String, List<double>> embeddings = const {},
    int limit = 20,
  }) async {
    if (candidates.isEmpty || limit <= 0) {
      return const [];
    }

    final cutoff = _now().toUtc().subtract(cooldown);
    final cooledDownIds = <String>{
      seed.id,
      ...queuedTrackIds,
      ...excludedTrackIds,
    };
    final playCounts = <String, int>{};

    for (final entry in recentHistory) {
      playCounts[entry.trackId] = (playCounts[entry.trackId] ?? 0) + 1;
      if (entry.playedAt.toUtc().isAfter(cutoff)) {
        cooledDownIds.add(entry.trackId);
      }
    }

    final seedArtist = seed.artist.trim().toLowerCase();
    final seedGenre = seed.genre?.trim().toLowerCase();
    final seedYear = seed.year;
    final seedEmbedding = embeddings[seed.id];

    final scored = <({Track track, double score})>[];
    final seenIds = <String>{};

    for (final candidate in candidates) {
      if (cooledDownIds.contains(candidate.id) || !seenIds.add(candidate.id)) {
        continue;
      }

      var score = 0.0;
      if (candidate.artist.trim().toLowerCase() == seedArtist &&
          seedArtist != 'unknown artist') {
        score += 5.0;
      }
      final candGenre = candidate.genre?.trim().toLowerCase();
      if (seedGenre != null &&
          seedGenre.isNotEmpty &&
          candGenre != null &&
          candGenre.isNotEmpty) {
        if (candGenre == seedGenre) {
          score += 3.0;
        } else if (candGenre.contains(seedGenre) ||
            seedGenre.contains(candGenre)) {
          score += 1.5;
        }
      }
      if (seedYear != null && candidate.year != null) {
        final diff = (seedYear - candidate.year!).abs();
        if (diff <= 3) {
          score += 1.0;
        }
      }
      final plays = playCounts[candidate.id] ?? 0;
      if (plays > 0) {
        score += (plays * 0.5).clamp(0.0, 3.0);
      }
      final candEmbedding = embeddings[candidate.id];
      if (seedEmbedding != null && candEmbedding != null) {
        final sim = EmbeddingRepository.cosineSimilarity(
          seedEmbedding,
          candEmbedding,
        );
        if (sim > 0) {
          score += sim * 4.0;
        }
      }
      scored.add((track: candidate, score: score));
    }

    scored.sort((a, b) => b.score.compareTo(a.score));
    return scored.take(limit).map((e) => e.track).toList(growable: false);
  }
}
