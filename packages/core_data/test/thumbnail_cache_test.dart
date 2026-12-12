import 'dart:io';
import 'dart:typed_data';

import 'package:core_data/core_data.dart';
import 'package:image/image.dart' as img;
import 'package:test/test.dart';

import 'helpers.dart';

void main() {
  test('deduplicates identical cover bytes into one 256x256 JPEG and persists thumbnailUri', () async {
    final dir = await Directory.systemTemp.createTemp('thumb-cache-test');
    addTearDown(() => dir.delete(recursive: true));
    final cache = ThumbnailCache(dir);

    final src = img.Image(width: 640, height: 480);
    img.fill(src, color: img.ColorRgb8(200, 40, 30));
    final bytes = Uint8List.fromList(img.encodePng(src));

    final uri1 = await cache.putIfAbsent(bytes);
    final uri2 = await cache.putIfAbsent(bytes);

    expect(uri1, isNotNull);
    expect(uri2, uri1);

    final file = File.fromUri(uri1!);
    expect(await file.exists(), isTrue);
    final decoded = img.decodeJpg(await file.readAsBytes())!;
    expect(decoded.width, 256);
    expect(decoded.height, 256);

    final files = dir.listSync().whereType<File>().toList();
    expect(files, hasLength(1));

    final db = openMemoryDb();
    addTearDown(db.close);
    final repo = DriftLibraryRepository(db);
    final track = sampleTrack('t1').copyWith(thumbnailUri: uri1);
    await repo.upsertTracks([track]);
    final stored = (await repo.allTracks()).singleWhere((t) => t.id == 't1');
    expect(stored.thumbnailUri, uri1);
  });
}
