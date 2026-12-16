import 'package:core_data/core_data.dart';
import 'package:core_data/src/mappers.dart';
import 'package:drift/drift.dart';
import 'package:test/test.dart';

import 'helpers.dart';

void main() {
  late AppDatabase db;

  setUp(() {
    db = openMemoryDb();
  });

  tearDown(() => db.close());

  test('runs in WAL mode with foreign keys enabled', () async {
    final journal = await db.customSelect('PRAGMA journal_mode').getSingle();
    expect(
      journal.data.values.single.toString().toLowerCase(),
      anyOf('wal', 'memory'),
    );

    final foreignKeys = await db
        .customSelect('PRAGMA foreign_keys')
        .getSingle();
    expect(foreignKeys.data.values.single, 1);
  });

  test('schema version is 14 (compact FTS5 without trigram bloat)', () async {
    final version = await db.customSelect('PRAGMA user_version').getSingle();
    expect(version.data.values.single, 14);
  });

  test('tracks store dominantColor as nullable ARGB int', () async {
    await db
        .into(db.tracks)
        .insert(
          TracksCompanion.insert(
            id: 't-color',
            title: 'Colored',
            dominantColor: const Value(0xFFF59E0B),
          ),
        );

    final row = await (db.select(
      db.tracks,
    )..where((t) => t.id.equals('t-color'))).getSingle();
    expect(row.dominantColor, 0xFFF59E0B);
    expect(row.toDomain().dominantColor, 0xFFF59E0B);
  });

  test('FTS5 index stays synchronized by triggers', () async {
    await db
        .into(db.tracks)
        .insert(
          TracksCompanion.insert(
            id: 't1',
            title: 'Night Drive',
            artist: const Value('Aurora'),
          ),
        );

    var rows = await db
        .customSelect(
          "SELECT title FROM tracks_fts WHERE tracks_fts MATCH 'night'",
        )
        .get();
    expect(rows.single.read<String>('title'), 'Night Drive');

    await (db.update(db.tracks)..where((t) => t.id.equals('t1'))).write(
      const TracksCompanion(album: Value('Neon')),
    );

    rows = await db
        .customSelect(
          "SELECT title FROM tracks_fts WHERE tracks_fts MATCH 'neon'",
        )
        .get();
    expect(rows, hasLength(1));

    await (db.delete(db.tracks)..where((t) => t.id.equals('t1'))).go();

    rows = await db
        .customSelect(
          "SELECT title FROM tracks_fts WHERE tracks_fts MATCH 'night'",
        )
        .get();
    expect(rows, isEmpty);
  });

  test('waveform peaks are stored as a blob', () async {
    await db
        .into(db.tracks)
        .insert(
          TracksCompanion.insert(
            id: 't1',
            title: 'Peaks',
            waveformPeaks: Value(Uint8List.fromList([1, 2, 3, 255])),
          ),
        );

    final row = await db.select(db.tracks).getSingle();
    expect(row.waveformPeaks, [1, 2, 3, 255]);
  });
}
