import 'dart:math' as math;

/// An acoustic or semantic embedding vector extracted for a [Track].
final class TrackEmbedding {
  const TrackEmbedding({
    required this.trackId,
    required this.vector,
    required this.modelVersion,
    required this.extractedAt,
  });

  final String trackId;
  final List<double> vector;
  final String modelVersion;
  final DateTime extractedAt;
}

/// Persistence boundary for on-device track embeddings.
abstract interface class EmbeddingRepository {
  Future<void> upsertEmbedding(TrackEmbedding embedding);

  Future<TrackEmbedding?> getEmbedding(String trackId);

  Future<Map<String, List<double>>> allEmbeddings();

  /// Computes cosine similarity in `[-1.0, 1.0]` between two vectors of equal
  /// length (returns `0.0` if lengths differ or either vector is zero-norm).
  static double cosineSimilarity(List<double> a, List<double> b) {
    if (a.isEmpty || a.length != b.length) return 0.0;
    var dot = 0.0;
    var normA = 0.0;
    var normB = 0.0;
    for (var i = 0; i < a.length; i++) {
      dot += a[i] * b[i];
      normA += a[i] * a[i];
      normB += b[i] * b[i];
    }
    final denom = math.sqrt(normA) * math.sqrt(normB);
    return denom == 0.0 ? 0.0 : (dot / denom).clamp(-1.0, 1.0);
  }
}
