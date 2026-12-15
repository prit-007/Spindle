import 'package:core_data/core_data.dart';
import 'package:core_domain/core_domain.dart';
import 'package:test/test.dart';

import 'helpers.dart';

void main() {
  test(
    'DriftEmbeddingRepository persists and retrieves Float32 embedding blobs',
    () async {
      final db = openMemoryDb();
      addTearDown(db.close);
      final repo = DriftEmbeddingRepository(db);

      final now = DateTime.utc(2026, 12, 8, 6);
      await repo.upsertEmbedding(
        TrackEmbedding(
          trackId: 't1',
          vector: const [0.5, 0.25, -0.75, 0.125],
          modelVersion: 'acoustic-v1',
          extractedAt: now,
        ),
      );

      final loaded = await repo.getEmbedding('t1');
      expect(loaded, isNotNull);
      expect(loaded!.modelVersion, 'acoustic-v1');
      expect(loaded.vector.length, 4);
      expect(loaded.vector[0], closeTo(0.5, 1e-6));
      expect(loaded.vector[2], closeTo(-0.75, 1e-6));

      final all = await repo.allEmbeddings();
      expect(all.keys, ['t1']);
    },
  );
}
