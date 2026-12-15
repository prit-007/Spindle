import 'dart:io';
import 'dart:typed_data';

import 'package:core_data/core_data.dart';
import 'package:image/image.dart' as img;
import 'package:test/test.dart';

import 'helpers.dart';

/// Fake native backend used to exercise the ThumbnailCache native seam.
final class _FakeNativeBackend implements ThumbnailBackend {
  _FakeNativeBackend({required this.success});

  final bool success;
  int generateCalls = 0;
  int hashCalls = 0;

  @override
  String? computeCoverHash(Uint8List coverArt) {
    hashCalls++;
    return 'fakehash${coverArt.length}';
  }

  @override
  String? generateThumbnail(Uint8List coverArt, String thumbDir) {
    generateCalls++;
    if (!success) return null;
    final src = img.Image(width: 64, height: 64);
    img.fill(src, color: img.ColorRgb8(10, 120, 240));
    final file = File('$thumbDir/fakehash${coverArt.length}.jpg')
      ..writeAsBytesSync(img.encodeJpg(src));
    return file.path;
  }

  @override
  int get thumbnailSize => 256;

  @override
  int get thumbnailQuality => 82;
}

void main() {
  test('uses the native backend digest + resizer when provided', () async {
    final dir = await Directory.systemTemp.createTemp('thumb-cache-native');
    addTearDown(() => dir.delete(recursive: true));

    final src = img.Image(width: 640, height: 480);
    img.fill(src, color: img.ColorRgb8(200, 40, 30));
    final bytes = Uint8List.fromList(img.encodePng(src));

    final backend = _FakeNativeBackend(success: true);
    final cache = ThumbnailCache(dir, native: backend);

    final uri1 = await cache.putIfAbsent(bytes);
    final uri2 = await cache.putIfAbsent(bytes);

    expect(uri1, isNotNull);
    expect(uri2, uri1);
    expect(File.fromUri(uri1!).existsSync(), isTrue);
    // Hashing runs per lookup (cheap), but the file is only ever generated once.
    expect(backend.hashCalls, 2);
    expect(backend.generateCalls, 1);
    expect(cache.thumbnailSize, 256);
    expect(cache.thumbnailQuality, 82);
  });

  test(
    'falls back to the Dart decoder when the native backend fails',
    () async {
      final dir = await Directory.systemTemp.createTemp('thumb-cache-fallback');
      addTearDown(() => dir.delete(recursive: true));

      final src = img.Image(width: 640, height: 480);
      img.fill(src, color: img.ColorRgb8(200, 40, 30));
      final bytes = Uint8List.fromList(img.encodePng(src));

      final backend = _FakeNativeBackend(success: false);
      final cache = ThumbnailCache(dir, native: backend);

      final uri = await cache.putIfAbsent(bytes);

      expect(uri, isNotNull);
      final decoded = img.decodeJpg(await File.fromUri(uri!).readAsBytes())!;
      expect(decoded.width, 256);
      expect(decoded.height, 256);
      expect(backend.generateCalls, 1);
    },
  );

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
