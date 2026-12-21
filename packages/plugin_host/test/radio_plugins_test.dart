import 'dart:convert';

import 'package:core_domain/core_domain.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:plugin_host/plugin_host.dart';
import 'package:test/test.dart';

void main() {
  group('RadioBrowserPlugin', () {
    test('auto-scans topvote stations when query is empty and resolves live stream', () async {
      late Uri capturedUri;
      final client = MockClient((request) async {
        capturedUri = request.url;
        return http.Response(
          jsonEncode([
            {
              'name': 'Groove FM',
              'url_resolved': 'https://stream.example.org/groove.mp3',
              'tags': 'ambient,chill',
              'country': 'US',
              'codec': 'mp3',
              'bitrate': 192,
              'favicon': 'https://stream.example.org/icon.png',
            },
          ]),
          200,
        );
      });

      final plugin = RadioBrowserPlugin(
        httpClient: AllowlistedHttpClient(
          allowedDomains: const {'all.api.radio-browser.info'},
          inner: client,
        ),
      );

      final tracks = await plugin.searchTracks('');
      expect(capturedUri.path, '/json/stations/topvote');
      expect(tracks, hasLength(1));
      expect(tracks.first.isLiveStream, isTrue);
      expect(tracks.first.title, 'Groove FM');
      expect(tracks.first.genre, 'ambient,chill');
      expect(tracks.first.artist, 'US');
      expect(tracks.first.bitrate, 192);

      final resolved = await plugin.resolveStream(tracks.first.id);
      expect(resolved.isLive, isTrue);
      expect(resolved.protocol, StreamProtocol.icecast);
      expect(resolved.url.toString(), 'https://stream.example.org/groove.mp3');
    });

    test('forwards genre tag, country, and min bitrate filters', () async {
      late Uri capturedUri;
      final client = MockClient((request) async {
        capturedUri = request.url;
        return http.Response('[]', 200);
      });

      final plugin = RadioBrowserPlugin(
        httpClient: AllowlistedHttpClient(
          allowedDomains: const {'all.api.radio-browser.info'},
          inner: client,
        ),
      );

      await plugin.searchWithFilters(
        genre: 'jazz',
        country: 'us',
        minBitrate: 128,
        limit: 15,
      );

      expect(capturedUri.path, '/json/stations/search');
      expect(capturedUri.queryParameters['tag'], 'jazz');
      expect(capturedUri.queryParameters['countrycode'], 'us');
      expect(capturedUri.queryParameters['bitrateMin'], '128');
      expect(capturedUri.queryParameters['limit'], '15');
    });
  });

  group('SomaFmPlugin', () {
    test(
      'parses SomaFM channels JSON into live radio Tracks and resolves stream',
      () async {
        final client = MockClient((request) async {
          expect(
            request.url.toString(),
            'https://api.somafm.com/channels.json',
          );
          return http.Response(
            jsonEncode({
              'channels': [
                {
                  'id': 'groovesalad',
                  'title': 'Groove Salad',
                  'description': 'Ambient/downtempo beats',
                  'genre': 'ambient|electronica',
                  'image': 'https://api.somafm.com/img/groovesalad120.png',
                  'playlists': [
                    {
                      'url': 'https://somafm.com/groovesalad256.pls',
                      'format': 'mp3',
                      'quality': 'highest',
                    },
                  ],
                },
              ],
            }),
            200,
          );
        });

        final plugin = SomaFmPlugin(
          httpClient: AllowlistedHttpClient(
            allowedDomains: const {'api.somafm.com', 'ice1.somafm.com'},
            inner: client,
          ),
        );

        final channels = await plugin.searchTracks('groove');
        expect(channels, hasLength(1));
        expect(channels.first.sourceId, 'somafm');
        expect(channels.first.title, 'Groove Salad');
        expect(channels.first.genre, 'ambient|electronica');
        expect(channels.first.isLiveStream, isTrue);

        final resolved = await plugin.resolveStream(channels.first.id);
        expect(resolved.isLive, isTrue);
        expect(resolved.protocol, StreamProtocol.icecast);
        expect(resolved.url.host, 'ice1.somafm.com');
      },
    );
  });

  group('RadioDirectoryScanner', () {
    test(
      'parses custom M3U and PLS station playlists from manual URLs',
      () async {
        final client = MockClient((request) async {
          if (request.url.path.endsWith('.m3u')) {
            return http.Response(
              '#EXTM3U\n'
              '#EXTINF:-1,Chillhop Radio\n'
              'https://radio.example.org/chillhop.mp3\n'
              '#EXTINF:-1,Nightwave Plaza\n'
              'https://plaza.one/mp3\n',
              200,
            );
          }
          return http.Response(
            '[playlist]\n'
            'File1=https://ice.example.org/ambient\n'
            'Title1=Ambient Space\n'
            'NumberOfEntries=1\n',
            200,
          );
        });

        final scanner = RadioDirectoryScanner(httpClient: client);
        final m3uTracks = await scanner.scanUrl(
          Uri.parse('https://radio.example.org/stations.m3u'),
        );
        expect(m3uTracks, hasLength(2));
        expect(m3uTracks.first.title, 'Chillhop Radio');
        expect(m3uTracks.first.isLiveStream, isTrue);

        final plsTracks = await scanner.scanUrl(
          Uri.parse('https://ice.example.org/listen.pls'),
        );
        expect(plsTracks, hasLength(1));
        expect(plsTracks.first.title, 'Ambient Space');
        expect(plsTracks.first.isLiveStream, isTrue);
      },
    );
  });
}
