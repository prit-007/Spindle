import 'dart:io';

import 'package:core_data/core_data.dart';
import 'package:drift/drift.dart' show Value;
import 'package:image/image.dart' as img;
import 'package:test/test.dart';

import 'helpers.dart';

void main() {
  late AppDatabase db;
  late Directory tempDir;
  late ThumbnailCache cache;

  setUp(() {
    db = openMemoryDb();
    tempDir = Directory.systemTemp.createTempSync('artwork_backfill_test');
    cache = ThumbnailCache(Directory('${tempDir.path}/thumbs'));
  });

  tearDown(() async {
    await db.close();
    if (tempDir.existsSync()) {
      tempDir.deleteSync(recursive: true);
    }
  });

  Future<Uri> writeCover(String name) async {
    final image = img.Image(width: 24, height: 24);
    img.fill(image, color: img.ColorRgb8(200, 60, 60));
    final file = File('${tempDir.path}/$name')
      ..writeAsBytesSync(img.encodePng(image));
    return file.uri;
  }

  Future<Map<String, ({String? thumbnailUri, String? artworkUri})>>
  rows() async {
    final records = await db.select(db.tracks).get();
    return {
      for (final row in records)
        row.id: (thumbnailUri: row.thumbnailUri, artworkUri: row.artworkUri),
    };
  }

  test(
    'generates thumbnails only for rows with artwork and no thumbnail',
    () async {
      final cover = await writeCover('cover.png');
      await db
          .into(db.tracks)
          .insert(
            TracksCompanion.insert(
              id: 'missing',
              title: 'Missing',
              artworkUri: Value(cover.toString()),
            ),
          );
      await db
          .into(db.tracks)
          .insert(
            TracksCompanion.insert(
              id: 'has',
              title: 'Has',
              artworkUri: Value(cover.toString()),
              thumbnailUri: Value(Uri.file('/existing.jpg').toString()),
            ),
          );
      await db
          .into(db.tracks)
          .insert(TracksCompanion.insert(id: 'none', title: 'None'));

      final generated = await ArtworkThumbnailBackfill(
        db,
        cache,
      ).backfillMissing();

      expect(generated, 1);
      final result = await rows();
      expect(result['missing']!.thumbnailUri, isNotNull);
      expect(result['has']!.thumbnailUri, Uri.file('/existing.jpg').toString());
      expect(result['none']!.thumbnailUri, isNull);

      // Idempotent: second pass has nothing left to do.
      expect(await ArtworkThumbnailBackfill(db, cache).backfillMissing(), 0);
    },
  );

  test('skips unreadable artwork without throwing', () async {
    await db
        .into(db.tracks)
        .insert(
          TracksCompanion.insert(
            id: 'broken',
            title: 'Broken',
            artworkUri: Value(
              Uri.file('${tempDir.path}/missing.png').toString(),
            ),
          ),
        );

    expect(await ArtworkThumbnailBackfill(db, cache).backfillMissing(), 0);
    expect((await rows())['broken']!.thumbnailUri, isNull);
  });

  test('respects the per-run limit', () async {
    final cover = await writeCover('same.png');
    for (var i = 0; i < 3; i++) {
      await db
          .into(db.tracks)
          .insert(
            TracksCompanion.insert(
              id: 't$i',
              title: 'T$i',
              artworkUri: Value(cover.toString()),
            ),
          );
    }

    expect(
      await ArtworkThumbnailBackfill(db, cache).backfillMissing(limit: 1),
      1,
    );
  });
}
