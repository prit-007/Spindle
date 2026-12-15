import 'dart:convert';

import 'package:core_domain/core_domain.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:plugin_host/plugin_host.dart';
import 'package:test/test.dart';

void main() {
  test(
    'JellyfinPlugin searches audio items and builds authenticated stream URLs',
    () async {
      final mock = MockClient((request) async {
        expect(request.headers['X-Emby-Token'], 'secret-key');
        return http.Response(
          jsonEncode({
            'Items': [
              {
                'Id': 'jf-1',
                'Name': 'Midnight Signal',
                'Artists': ['Aurora'],
                'Album': 'Neon',
                'RunTimeTicks': 1800000000,
                'Container': 'flac',
              },
            ],
          }),
          200,
        );
      });

      final plugin = JellyfinPlugin(
        baseUrl: Uri.parse('https://jf.example.com'),
        apiKey: 'secret-key',
        userId: 'u1',
        httpClient: AllowlistedHttpClient(
          allowedDomains: {'jf.example.com'},
          inner: mock,
        ),
      );

      final hits = await plugin.searchTracks('Midnight');
      expect(hits, hasLength(1));
      expect(hits.first.title, 'Midnight Signal');
      expect(hits.first.format, 'FLAC');

      final stream = await plugin.resolveStream(hits.first.id);
      expect(stream.url.path, contains('/Audio/jf-1/universal'));
      expect(stream.headers['X-Emby-Token'], 'secret-key');
    },
  );

  test(
    'WebDavPlugin searches and resolves Basic-auth Range stream URLs',
    () async {
      final mock = MockClient((request) async {
        expect(request.headers['Authorization'], startsWith('Basic '));
        return http.Response(
          jsonEncode([
            {
              'path': 'Ambient/Drift.flac',
              'title': 'Drift',
              'artist': 'Kiasmos',
              'format': 'FLAC',
              'durationSeconds': 240,
            },
          ]),
          200,
        );
      });

      final plugin = WebDavPlugin(
        baseUrl: Uri.parse('https://cloud.example.com/dav/Music'),
        username: 'user',
        password: 'app-password',
        httpClient: AllowlistedHttpClient(
          allowedDomains: {'cloud.example.com'},
          inner: mock,
        ),
      );

      final hits = await plugin.searchTracks('Drift');
      expect(hits, hasLength(1));
      final stream = await plugin.resolveStream(hits.first.id);
      expect(
        stream.url.toString(),
        'https://cloud.example.com/dav/Music/Ambient/Drift.flac',
      );
      expect(stream.headers['Authorization'], startsWith('Basic '));
    },
  );

  test(
    'RadioBrowserPlugin returns live stream tracks with isLiveStream=true',
    () async {
      final mock = MockClient((request) async {
        return http.Response(
          jsonEncode([
            {
              'name': 'Groove Salad',
              'url_resolved': 'https://ice.somafm.com/groovesalad-128-mp3',
              'tags': 'ambient,chill',
              'codec': 'mp3',
              'bitrate': 128,
            },
          ]),
          200,
        );
      });

      final plugin = RadioBrowserPlugin(
        httpClient: AllowlistedHttpClient(
          allowedDomains: {'all.api.radio-browser.info'},
          inner: mock,
        ),
      );

      final hits = await plugin.searchTracks('Groove');
      expect(hits, hasLength(1));
      expect(hits.first.isLiveStream, isTrue);
      expect(hits.first.format, 'MP3');
    },
  );

  test(
    'PluginRepositoryClient parses catalog and rejects wildcard domains',
    () async {
      final validMock = MockClient(
        (_) async => http.Response(
          jsonEncode({
            'id': 'community',
            'name': 'Community Repo',
            'plugins': [
              {
                'id': 'ext_1',
                'name': 'Community Mix',
                'version': '1.2.0',
                'description': 'External sandboxed source',
                'capabilities': ['contentResolver', 'searchSuggestionProvider'],
                'allowedDomains': ['api.community.example'],
              },
            ],
          }),
          200,
        ),
      );

      final client = PluginRepositoryClient(httpClient: validMock);
      final res = await client.fetchCatalog(
        Uri.parse('https://repo.community.example/repo.json'),
        installedVersions: const {'ext_1': '1.0.0'},
      );
      expect(res.items, hasLength(1));
      expect(res.items.first.hasUpdate, isTrue);

      final badMock = MockClient(
        (_) async => http.Response(
          jsonEncode({
            'id': 'bad',
            'name': 'Bad Repo',
            'plugins': [
              {
                'id': 'evil',
                'name': 'Evil',
                'version': '1.0.0',
                'capabilities': ['contentResolver'],
                'allowedDomains': ['*'],
              },
            ],
          }),
          200,
        ),
      );

      final badClient = PluginRepositoryClient(httpClient: badMock);
      await expectLater(
        badClient.fetchCatalog(Uri.parse('https://bad.example/repo.json')),
        throwsA(isA<DomainException>()),
      );
    },
  );

  test('ListenBrainzPlugin submits listen batch with Token header', () async {
    String? authHeader;
    Map<String, dynamic>? body;
    final mock = MockClient((request) async {
      authHeader = request.headers['Authorization'];
      body = jsonDecode(request.body) as Map<String, dynamic>;
      return http.Response(jsonEncode({'status': 'ok'}), 200);
    });

    final plugin = ListenBrainzPlugin(
      userToken: 'lb-secret-token',
      username: 'audiophile',
      httpClient: AllowlistedHttpClient(
        allowedDomains: {'api.listenbrainz.org'},
        inner: mock,
      ),
    );

    final ok = await plugin.submitListens([
      {
        'listened_at': 1700000000,
        'track_metadata': {
          'artist_name': 'Aurora',
          'track_name': 'Night Drive',
        },
      },
    ]);
    expect(ok, isTrue);
    expect(authHeader, 'Token lb-secret-token');
    expect(body?['listen_type'], 'import');
  });
}
