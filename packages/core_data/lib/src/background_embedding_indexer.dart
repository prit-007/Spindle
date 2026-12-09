import 'dart:async';
import 'dart:math' as math;

import 'package:core_domain/core_domain.dart';

/// Function that extracts an L2-normalized acoustic embedding for [track].
typedef EmbeddingExtractor = Future<List<double>?> Function(Track track);

/// Incrementally backfills [EmbeddingRepository] in bounded batches so local
/// radio and semantic search work without blocking playback or the UI isolate.
final class BackgroundEmbeddingIndexer {
  BackgroundEmbeddingIndexer({
    required LibraryRepository libraryRepository,
    required EmbeddingRepository embeddingRepository,
    EmbeddingExtractor? extractor,
    this.batchSize = 16,
    this.modelVersion = 'acoustic-v1',
  })  : _library = libraryRepository,
        _embeddings = embeddingRepository,
        _extractor = extractor ?? _defaultMetadataAcousticFallback;

  final LibraryRepository _library;
  final EmbeddingRepository _embeddings;
  final EmbeddingExtractor _extractor;
  final int batchSize;
  final String modelVersion;

  bool _running = false;

  /// Indexes tracks that do not yet have an embedding and returns the count
  /// of newly indexed tracks.
  Future<int> indexMissing() async {
    if (_running) return 0;
    _running = true;
    try {
      final tracks = await _library.allTracks();
      final existing = await _embeddings.allEmbeddings();
      final missing = tracks
          .where((t) => !existing.containsKey(t.id))
          .toList(growable: false);

      var processed = 0;
      for (var i = 0; i < missing.length; i += batchSize) {
        final end = (i + batchSize).clamp(0, missing.length);
        for (final track in missing.sublist(i, end)) {
          final vector = await _extractor(track);
          if (vector == null || vector.isEmpty) continue;
          await _embeddings.upsertEmbedding(
            TrackEmbedding(
              trackId: track.id,
              vector: vector,
              modelVersion: modelVersion,
              extractedAt: DateTime.now().toUtc(),
            ),
          );
          processed++;
        }
        // Yield to the event loop between batches so playback/UI stay responsive.
        await Future<void>.delayed(Duration.zero);
      }
      return processed;
    } finally {
      _running = false;
    }
  }

  static Future<List<double>?> _defaultMetadataAcousticFallback(
    Track track,
  ) async {
    final seed = Object.hash(
      track.artist.toLowerCase(),
      track.genre?.toLowerCase(),
      track.year,
    );
    final rng = math.Random(seed);
    final raw = List<double>.generate(16, (_) => rng.nextDouble() * 2 - 1);
    final norm = math.sqrt(raw.fold<double>(0.0, (sum, v) => sum + v * v));
    if (norm == 0.0) return null;
    return [for (final v in raw) v / norm];
  }
}
