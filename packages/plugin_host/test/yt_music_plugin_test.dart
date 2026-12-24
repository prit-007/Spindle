import 'dart:convert';

import 'package:core_domain/core_domain.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:plugin_host/plugin_host.dart';
import 'package:test/test.dart';

void main() {
  group('YtMusicPlugin', () {
    test(
      'searchTracks parses Piped music_songs JSON into remote Tracks',
      () async {
        final mockClient = MockClient((request) async {
          expect(request.url.path, '/search');
          expect(request.url.queryParameters['q'], 'lofi beats');
          expect(request.url.queryParameters['filter'], 'music_songs');
          return http.Response(
            jsonEncode({
              'items': [
                {
                  'url': '/watch?v=abc123XYZ',
                  'title': 'Midnight Study',
                  'uploaderName': 'Chillhop',
                  'duration': 185,
                  'thumbnail': 'https://pipedproxy.kavin.rocks/thumb.jpg',
                },
              ],
            }),
            200,
          );
        });

        final plugin = YtMusicPlugin(
          httpClient: AllowlistedHttpClient(
            allowedDomains: const {'pipedapi.kavin.rocks'},
            inner: mockClient,
          ),
        );

        final tracks = await plugin.searchTracks('lofi beats', limit: 10);
        expect(tracks, hasLength(1));
        final track = tracks.first;
        expect(track.id, 'abc123XYZ');
        expect(track.title, 'Midnight Study');
        expect(track.artist, 'Chillhop');
        expect(track.duration, const Duration(seconds: 185));
        expect(track.sourceId, 'ytmusic');
      },
    );

    test(
      'resolveStream selects audio stream matching requested AudioQuality',
      () async {
        final mockClient = MockClient((request) async {
          expect(request.url.path, '/streams/abc123XYZ');
          return http.Response(
            jsonEncode({
              'audioStreams': [
                {
                  'url': 'https://cdn.example.com/low.m4a',
                  'codec': 'mp4a.40.2',
                  'bitrate': 64000,
                },
                {
                  'url': 'https://cdn.example.com/high.opus',
                  'codec': 'opus',
                  'bitrate': 160000,
                },
              ],
            }),
            200,
          );
        });

        final plugin = YtMusicPlugin(
          httpClient: AllowlistedHttpClient(
            allowedDomains: const {'pipedapi.kavin.rocks'},
            inner: mockClient,
          ),
        );

        final high = await plugin.resolveStream(
          'abc123XYZ',
          preferred: AudioQuality.high,
        );
        expect(high.url.toString(), 'https://cdn.example.com/high.opus');
        expect(high.codec, 'opus');
        expect(high.bitrateKbps, 160);

        final low = await plugin.resolveStream(
          'abc123XYZ',
          preferred: AudioQuality.low,
        );
        expect(low.url.toString(), 'https://cdn.example.com/low.m4a');
        expect(low.bitrateKbps, 64);
      },
    );

    test(
      'resolveStream throws PluginNetworkException on HTTP error status',
      () async {
        final mockClient = MockClient(
          (_) async => http.Response('rate limited', 429),
        );
        final plugin = YtMusicPlugin(
          httpClient: AllowlistedHttpClient(
            allowedDomains: const {'pipedapi.kavin.rocks'},
            inner: mockClient,
          ),
        );

        await expectLater(
          plugin.resolveStream('abc123XYZ'),
          throwsA(
            isA<PluginNetworkException>().having(
              (e) => e.statusCode,
              'statusCode',
              429,
            ),
          ),
        );
      },
    );

    test(
      'searchTracks falls back across public Piped mirrors when primary fails',
      () async {
        final hostsTried = <String>[];
        final mockClient = MockClient((request) async {
          hostsTried.add(request.url.host);
          if (request.url.host == 'pipedapi.kavin.rocks') {
            return http.Response('rate limited', 429);
          }
          return http.Response(
            '{"items":[{"url":"/watch?v=xyz123","title":"Mirrored Song","uploaderName":"Artist","duration":180}]}',
            200,
          );
        });
        final plugin = YtMusicPlugin(
          fallbackInstanceUrls: const [
            'https://pipedapi.kavin.rocks',
            'https://pipedapi.adminforge.de',
          ],
          httpClient: AllowlistedHttpClient(
            allowedDomains: const {
              'pipedapi.kavin.rocks',
              'pipedapi.adminforge.de',
            },
            inner: mockClient,
          ),
        );

        final results = await plugin.searchTracks('mirrored');
        expect(hostsTried, ['pipedapi.kavin.rocks', 'pipedapi.adminforge.de']);
        expect(results, hasLength(1));
        expect(results.first.title, 'Mirrored Song');
      },
    );
  });
}
