import 'package:core_data/core_data.dart';
import 'package:core_domain/core_domain.dart';
import 'package:test/test.dart';

import 'helpers.dart';

void main() {
  test('BackgroundEmbeddingIndexer extracts missing embeddings in batches and skips existing', () async {
    final db = openMemoryDb();
    addTearDown(db.close);
    final libraryRepo = DriftLibraryRepository(db);
    final embeddingRepo = DriftEmbeddingRepository(db);

    await libraryRepo.upsertTracks([
      sampleTrack('t1', title: 'Already Done'),
      sampleTrack('t2', title: 'Needs Embed A'),
      sampleTrack('t3', title: 'Needs Embed B'),
    ]);

    await embeddingRepo.upsertEmbedding(
      TrackEmbedding(
        trackId: 't1',
        vector: const [1.0, 0.0],
        modelVersion: 'acoustic-v1',
        extractedAt: DateTime.utc(2026, 12, 8),
      ),
    );

    final extractedIds = <String>[];
    final indexer = BackgroundEmbeddingIndexer(
      libraryRepository: libraryRepo,
      embeddingRepository: embeddingRepo,
      extractor: (track) async {
        extractedIds.add(track.id);
        return [0.6, 0.8];
      },
      batchSize: 1,
    );

    final processed = await indexer.indexMissing();
    expect(processed, 2);
    expect(extractedIds, unorderedEquals(['t2', 't3']));

    final all = await embeddingRepo.allEmbeddings();
    expect(all.keys, unorderedEquals(['t1', 't2', 't3']));
  });
}
