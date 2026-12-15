import 'dart:convert';

import 'package:audio_engine/src/lyrics/lrclib_client.dart';
import 'package:core_domain/core_domain.dart';
import 'package:http/http.dart';
import 'package:http/testing.dart';
import 'package:flutter_test/flutter_test.dart';

Track _track({
  String id = '1',
  String title = 'Song',
  String artist = 'Artist',
  int durationSeconds = 120,
}) => Track(
  id: id,
  title: title,
  artist: artist,
  duration: Duration(seconds: durationSeconds),
  uri: Uri.file('/music/$id.flac'),
);

void main() {
  group('LrclibClient normalization', () {
    test('strips remaster and deluxe suffixes', () {
      expect(LrclibClient.normalize('Song (Remastered)'), 'song');
      expect(LrclibClient.normalize('Song [Deluxe Edition]'), 'song');
    });

    test('strips feat. and trailing dash suffixes', () {
      expect(LrclibClient.normalize('Song feat. Someone'), 'song');
      expect(LrclibClient.normalize('Artist - Song - Live'), 'artist - song');
    });

    test('collapses whitespace', () {
      expect(LrclibClient.normalize('  Song    Title  '), 'song title');
    });
  });

  group('LrclibClient fetch', () {
    test('parses synced LRC from /api/get', () async {
      final client = LrclibClient(
        client: MockClient((req) async {
          expect(req.url.path, '/api/get');
          expect(req.url.queryParameters['duration'], '120');
          return Response(
            jsonEncode({
              'lyrics': '[00:00.00]Hello\n[00:02.50]World',
              'plainLyrics': null,
              'instrumental': false,
            }),
            200,
          );
        }),
      );

      final payload = await client.fetch(_track());

      expect(payload, isNotNull);
      expect(payload!.source, 'lrclib');
      expect(payload.hasWordSync, isFalse);
      expect(payload.plainText, isNull);
      expect(payload.lines, hasLength(2));
      expect(payload.lines.first.text, 'Hello');
      expect(payload.lines.first.start, Duration.zero);
      expect(
        payload.lines.first.end,
        const Duration(seconds: 2, milliseconds: 500),
      );
      expect(payload.lines.last.text, 'World');
      expect(
        payload.lines.last.start,
        const Duration(seconds: 2, milliseconds: 500),
      );
      expect(payload.lines.last.end, isNull);
    });

    test('uses plainLyrics when synced lyrics are absent', () async {
      final client = LrclibClient(
        client: MockClient((req) async {
          return Response(
            jsonEncode({
              'lyrics': null,
              'plainLyrics': 'Just some words',
              'instrumental': false,
            }),
            200,
          );
        }),
      );

      final payload = await client.fetch(_track());

      expect(payload, isNotNull);
      expect(payload!.lines, isEmpty);
      expect(payload.plainText, 'Just some words');
    });

    test('treats instrumental as a miss', () async {
      final client = LrclibClient(
        client: MockClient((req) async {
          return Response(jsonEncode({'instrumental': true}), 200);
        }),
      );

      expect(await client.fetch(_track()), isNull);
    });

    test('falls back to /api/v2/search when /api/get misses', () async {
      var getCalls = 0;
      var searchCalls = 0;
      final client = LrclibClient(
        client: MockClient((req) async {
          if (req.url.path == '/api/get') {
            getCalls++;
            return Response('null', 404);
          }
          searchCalls++;
          return Response(
            jsonEncode([
              {
                'lyrics': '[00:00.00]Search result',
                'plainLyrics': null,
                'instrumental': false,
              },
            ]),
            200,
          );
        }),
      );

      final payload = await client.fetch(_track());

      expect(getCalls, 1);
      expect(searchCalls, 1);
      expect(payload, isNotNull);
      expect(payload!.lines.first.text, 'Search result');
    });

    test('returns null when both endpoints miss', () async {
      final client = LrclibClient(
        client: MockClient((req) async {
          if (req.url.path == '/api/get') {
            return Response('null', 404);
          }
          return Response('[]', 200);
        }),
      );

      expect(await client.fetch(_track()), isNull);
    });

    test('does not crash on network error', () async {
      final client = LrclibClient(
        client: MockClient((req) async {
          throw Exception('boom');
        }),
      );

      expect(await client.fetch(_track()), isNull);
    });

    test(
      'parses syncedLyrics from LRCLIB /api/get and falls back to /api/search',
      () async {
        final paths = <String>[];
        final client = LrclibClient(
          client: MockClient((req) async {
            paths.add(req.url.path);
            if (req.url.path == '/api/get' ||
                req.url.path == '/api/v2/search') {
              return Response('null', 404);
            }
            if (req.url.path == '/api/search') {
              return Response(
                jsonEncode([
                  {
                    'syncedLyrics': '[00:01.50]Synced line',
                    'plainLyrics': 'Synced line',
                    'instrumental': false,
                  },
                ]),
                200,
              );
            }
            return Response('null', 404);
          }),
        );

        final payload = await client.fetch(_track());
        expect(payload, isNotNull);
        expect(payload!.lines, hasLength(1));
        expect(payload.lines.first.text, 'Synced line');
        expect(paths, contains('/api/search'));
      },
    );

    test(
      'decodes UTF-8 multilingual lyrics even when charset header is omitted',
      () async {
        final utf8Bytes = utf8.encode(
          jsonEncode({
            'syncedLyrics': '[00:01.00]जान से गुज़रते हैं\n[00:04.00]جان سے گزرتے ہیں\n[00:07.00]夜に駆ける',
            'instrumental': false,
          }),
        );
        final client = LrclibClient(
          client: MockClient((req) async {
            return Response.bytes(
              utf8Bytes,
              200,
              headers: {'content-type': 'application/json'},
            );
          }),
        );

        final payload = await client.fetch(_track());
        expect(payload, isNotNull);
        expect(payload!.lines.map((l) => l.text).toList(), [
          'जान से गुज़रते हैं',
          'جان سے گزرتے ہیں',
          '夜に駆ける',
        ]);
      },
    );
  });
}
