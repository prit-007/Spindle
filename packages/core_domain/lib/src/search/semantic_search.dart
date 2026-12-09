import '../contracts/embedding_repository.dart';
import '../models/track.dart';

/// Combines lexical keyword matching (FTS5 / title / artist / album) with
/// cosine similarity over stored embeddings so exact matches always rank first.
abstract final class SemanticSearchScorer {
  static List<Track> rank({
    required String query,
    required List<Track> candidates,
    List<double>? queryEmbedding,
    Map<String, List<double>> trackEmbeddings = const {},
    int limit = 50,
  }) {
    final normalized = query.trim().toLowerCase();
    final scored = <({Track track, double score})>[];

    for (final track in candidates) {
      var score = 0.0;
      if (normalized.isNotEmpty) {
        final title = track.title.toLowerCase();
        final artist = track.artist.toLowerCase();
        final album = (track.album ?? '').toLowerCase();
        if (title == normalized) {
          score += 10.0;
        } else if (title.contains(normalized)) {
          score += 6.0;
        }
        if (artist.contains(normalized)) {
          score += 4.0;
        }
        if (album.contains(normalized)) {
          score += 2.5;
        }
      }

      final trackVec = trackEmbeddings[track.id];
      if (queryEmbedding != null &&
          queryEmbedding.isNotEmpty &&
          trackVec != null) {
        final sim = EmbeddingRepository.cosineSimilarity(
          queryEmbedding,
          trackVec,
        );
        if (sim > 0) {
          score += sim * 2.0;
        }
      }

      scored.add((track: track, score: score));
    }

    scored.sort((a, b) => b.score.compareTo(a.score));
    return scored.take(limit).map((e) => e.track).toList(growable: false);
  }
}
