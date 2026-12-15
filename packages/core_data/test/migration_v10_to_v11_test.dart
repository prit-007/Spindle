import 'package:core_data/core_data.dart';
import 'package:drift/drift.dart';
import 'package:test/test.dart';

import 'helpers.dart';

void main() {
  test(
    'Tracks table includes sortKey column with default # and persists values',
    () async {
      final db = openMemoryDb();
      addTearDown(db.close);

      await db
          .into(db.tracks)
          .insert(
            TracksCompanion.insert(
              id: 't1',
              title: 'कबीरा',
              artist: const Value('Arijit Singh'),
              durationMs: const Value(240000),
              uri: const Value('file:///kabira.flac'),
            ),
          );

      final row = await (db.select(
        db.tracks,
      )..where((t) => t.id.equals('t1'))).getSingle();
      expect(row.sortKey, '#');

      await (db.update(db.tracks)..where((t) => t.id.equals('t1'))).write(
        const TracksCompanion(sortKey: Value('K')),
      );
      final updated = await (db.select(
        db.tracks,
      )..where((t) => t.id.equals('t1'))).getSingle();
      expect(updated.sortKey, 'K');
    },
  );
}
