import 'dart:typed_data';

import 'package:core_domain/core_domain.dart';

import 'database.dart';

/// Drift/SQLite implementation of [EmbeddingRepository] storing compact
/// IEEE-754 `Float32List` blobs per track.
final class DriftEmbeddingRepository implements EmbeddingRepository {
  DriftEmbeddingRepository(this._db);

  final AppDatabase _db;

  @override
  Future<void> upsertEmbedding(TrackEmbedding embedding) async {
    final floats = Float32List.fromList(embedding.vector);
    final bytes = floats.buffer.asUint8List();
    await _db.into(_db.trackEmbeddings).insertOnConflictUpdate(
          TrackEmbeddingsCompanion.insert(
            trackId: embedding.trackId,
            vectorBlob: bytes,
            modelVersion: embedding.modelVersion,
            extractedAtMs: embedding.extractedAt.toUtc().millisecondsSinceEpoch,
          ),
        );
  }

  @override
  Future<TrackEmbedding?> getEmbedding(String trackId) async {
    final row = await (_db.select(_db.trackEmbeddings)
          ..where((t) => t.trackId.equals(trackId)))
        .getSingleOrNull();
    if (row == null) return null;
    return TrackEmbedding(
      trackId: row.trackId,
      vector: _decodeBlob(row.vectorBlob),
      modelVersion: row.modelVersion,
      extractedAt: DateTime.fromMillisecondsSinceEpoch(
        row.extractedAtMs,
        isUtc: true,
      ),
    );
  }

  @override
  Future<Map<String, List<double>>> allEmbeddings() async {
    final rows = await _db.select(_db.trackEmbeddings).get();
    return {
      for (final row in rows) row.trackId: _decodeBlob(row.vectorBlob),
    };
  }

  static List<double> _decodeBlob(Uint8List bytes) {
    final aligned = Uint8List.fromList(bytes);
    final floats = aligned.buffer.asFloat32List();
    return [for (final v in floats) v.toDouble()];
  }
}
