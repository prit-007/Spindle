import 'dart:io';

import 'package:core_data/core_data.dart';
import 'package:test/test.dart';

void main() {
  group('scanDirectory', () {
    late Directory dir;

    setUp(() async {
      dir = await Directory.systemTemp.createTemp('music_scanner_test_');
      await File('${dir.path}/song one.flac').create();
      await File('${dir.path}/song two.mp3').create();
      await File('${dir.path}/ignore me.txt').create();
      await File('${dir.path}/deep/track.ogg').create(recursive: true);
    });

    tearDown(() async {
      await dir.delete(recursive: true);
    });

    test('emits only audio files in batches with file metadata', () async {
      final batches = <List<Map<String, dynamic>>>[];
      await scanDirectory(
        dir.path,
        onBatch: (batch) {
          batches.add(batch);
        },
      );

      final ids = batches
          .expand((b) => b)
          .map((m) => m['id'] as String)
          .toSet();
      expect(ids, hasLength(3));
      expect(
        ids,
        containsAll([
          '${dir.path}/song one.flac',
          '${dir.path}/song two.mp3',
          '${dir.path}/deep/track.ogg',
        ]),
      );
      expect(ids, isNot(contains('${dir.path}/ignore me.txt')));

      final track = batches
          .expand((b) => b)
          .firstWhere((m) => m['id'] == '${dir.path}/song one.flac');
      expect(track['sourceId'], 'local');
      expect(track['title'], 'song one');
      expect(track['artist'], 'Unknown Artist');
      expect(track['durationMs'], 0);
      expect(track['uri'], Uri.file('${dir.path}/song one.flac').toString());
      expect(track['waveformPeaks'], isNull);
      expect(track['byteSize'], 0);
    });

    test('flushes partial final batch', () async {
      final batches = <List<Map<String, dynamic>>>[];
      await scanDirectory(
        dir.path,
        onBatch: (batch) {
          batches.add(batch);
        },
      );

      expect(batches.length, 1);
      expect(batches[0].length, 3);
    });

    test('returns without error when root does not exist', () async {
      final emitted = <int>[];
      await scanDirectory(
        '${dir.path}/does-not-exist',
        onBatch: (batch) {
          emitted.add(batch.length);
        },
      );
      expect(emitted, isEmpty);
    });
  });

  group('runInIsolate', () {
    late Directory dir;

    setUp(() async {
      dir = await Directory.systemTemp.createTemp(
        'music_scanner_isolate_test_',
      );
      await File('${dir.path}/isolate track.m4a').create();
    });

    tearDown(() async {
      await dir.delete(recursive: true);
    });

    test('delivers batches across an isolate boundary', () async {
      final emitted = <List<Map<String, dynamic>>>[];
      await runInIsolate(
        dir.path,
        onBatch: (batch) {
          emitted.add(batch);
        },
      );

      final ids = emitted
          .expand((b) => b)
          .map((m) => m['id'] as String)
          .toList();
      expect(ids, ['${dir.path}/isolate track.m4a']);
    });
  });
}
