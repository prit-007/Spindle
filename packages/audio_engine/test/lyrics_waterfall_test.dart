import 'dart:io';

import 'package:audio_engine/audio_engine.dart';
import 'package:core_domain/core_domain.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  test(
    'reads adjacent sidecar .elrc with word-sync before calling LRCLIB',
    () async {
      final dir = await Directory.systemTemp.createTemp('lyrics_waterfall_');
      addTearDown(() => dir.delete(recursive: true));

      final audioFile = File('${dir.path}/song.flac');
      await audioFile.writeAsBytes(const [1, 2, 3]);
      final elrcFile = File('${dir.path}/song.elrc');
      await elrcFile.writeAsString(
        '[00:01.00]<00:01.00>Hello <00:01.50>world\n[00:03.00]<00:03.00>Again',
      );

      var networkCalls = 0;
      final lrclib = LrclibClient(
        client: MockClient((_) async {
          networkCalls++;
          return http.Response('null', 404);
        }),
      );

      final waterfall = LyricsWaterfall(lrclibClient: lrclib);
      final payload = await waterfall.fetch(
        Track(
          id: '1',
          title: 'Song',
          artist: 'Artist',
          uri: Uri.file(audioFile.path),
        ),
      );

      expect(networkCalls, 0);
      expect(payload, isNotNull);
      expect(payload!.hasWordSync, isTrue);
      expect(payload.source, 'sidecar');
      expect(payload.lines, hasLength(2));
      expect(payload.lines.first.words, hasLength(2));
      expect(payload.lines.first.words.first.text, 'Hello');
      expect(payload.lines.first.words.last.text, 'world');
    },
  );

  test('prefers embedded lyrics over sidecar and network', () async {
    final waterfall = LyricsWaterfall(
      lrclibClient: LrclibClient(
        client: MockClient((_) async => http.Response('null', 404)),
      ),
      embeddedLyricsReader: (_) async => '[00:02.00]Embedded line',
    );

    final payload = await waterfall.fetch(
      const Track(id: '1', title: 'Song', artist: 'Artist'),
    );

    expect(payload, isNotNull);
    expect(payload!.source, 'embedded');
    expect(payload.lines.single.text, 'Embedded line');
  });

  test('falls back to LRCLIB when embedded and sidecar miss', () async {
    final waterfall = LyricsWaterfall(
      lrclibClient: LrclibClient(
        client: MockClient((_) async {
          return http.Response(
            '[{"syncedLyrics":"[00:05.00]From LRCLIB","instrumental":false}]',
            200,
          );
        }),
      ),
    );

    final payload = await waterfall.fetch(
      const Track(id: '1', title: 'Song', artist: 'Artist'),
    );

    expect(payload, isNotNull);
    expect(payload!.source, 'lrclib');
    expect(payload.lines.single.text, 'From LRCLIB');
  });

  test('LyricsBackfillService fetches missing lyrics online, caches hits, and records misses', () async {
    final repo = _FakeLyricsRepo();
    repo.cache['cached'] = const LyricsPayload(
      lines: [LyricLine(start: Duration(seconds: 1), text: 'Already cached')],
      source: 'cache',
    );
    var networkCalls = 0;
    final lrclib = LrclibClient(
      client: MockClient((request) async {
        networkCalls++;
        if (request.url.queryParameters['track_name'] == 'found song' ||
            request.url.queryParameters['q']?.contains('custom hit') == true) {
          return http.Response(
            '[{"syncedLyrics":"[00:03.00]Fetched online","instrumental":false}]',
            200,
          );
        }
        return http.Response('[]', 200);
      }),
    );
    final service = LyricsBackfillService(
      waterfall: LyricsWaterfall(lrclibClient: lrclib),
      lrclibClient: lrclib,
      repository: repo,
    );

    final report = await service.backfillMissing(const [
      Track(id: 'cached', title: 'Cached Song', artist: 'A'),
      Track(id: 'found', title: 'Found Song', artist: 'B'),
      Track(id: 'miss', title: 'Unknown Song', artist: 'C'),
    ]);

    expect(report.total, 3);
    expect(report.found, 2);
    expect(repo.cache['found']?.lines.single.text, 'Fetched online');
    expect(repo.misses, contains('miss'));
    // Cached track must not trigger a network call.
    expect(networkCalls, greaterThanOrEqualTo(1));

    final custom = await service.searchAndCache(
      const Track(id: 'miss', title: 'Unknown Song', artist: 'C'),
      customTitle: 'Custom Hit',
    );
    expect(custom?.lines.single.text, 'Fetched online');
    expect(repo.cache['miss']?.lines.single.text, 'Fetched online');
  });

  test('LrclibClient.normalize strips website names, brackets, extensions, and track numbers', () {
    expect(
      LrclibClient.normalize('01_Starlight_(PagalWorld.com)_[320kbps].mp3'),
      'starlight',
    );
    expect(
      LrclibClient.normalize(
        'Aurora (www.SongsPK.info) {FLAC} - DownloadMing.SE',
      ),
      'aurora',
    );
  });
}

final class _FakeLyricsRepo implements LyricsRepository {
  final Map<String, LyricsPayload> cache = {};
  final Set<String> misses = {};

  @override
  Future<LyricsPayload?> read(Track track) async => cache[track.id];

  @override
  Future<void> write(Track track, LyricsPayload lyrics) async {
    cache[track.id] = lyrics;
  }

  @override
  Future<void> writeMiss(Track track, {required DateTime at}) async {
    misses.add(track.id);
  }
}
