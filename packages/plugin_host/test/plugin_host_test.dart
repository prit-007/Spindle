import 'package:core_domain/core_domain.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:plugin_host/plugin_host.dart';
import 'package:test/test.dart';

final class _MockPlugin implements MusicProviderPlugin {
  _MockPlugin({
    required this.manifest,
    this.tracks = const [],
    this.stream,
    this.throwOnResolve,
    this.delay = Duration.zero,
  });

  @override
  final PluginManifest manifest;
  final List<Track> tracks;
  final ResolvedStream? stream;
  final Object? throwOnResolve;
  final Duration delay;

  @override
  Future<List<Track>> fetchChartOrFeed(String feedId) async => tracks;

  @override
  Future<LyricsPayload?> fetchLyrics(Track track) async => null;

  @override
  Future<ResolvedStream> resolveStream(
    String providerTrackId, {
    AudioQuality preferred = AudioQuality.high,
  }) async {
    if (delay > Duration.zero) {
      await Future<void>.delayed(delay);
    }
    if (throwOnResolve != null) {
      throw throwOnResolve!;
    }
    return stream!;
  }

  @override
  Future<List<Track>> searchTracks(String query, {int limit = 25}) async =>
      tracks;
}

void main() {
  test('AllowlistedHttpClient rejects undeclared hosts', () async {
    final client = AllowlistedHttpClient(
      allowedDomains: {'music.example.com'},
      inner: MockClient((_) async => http.Response('{}', 200)),
    );

    final ok = await client.get(Uri.https('music.example.com', '/rest/ping'));
    expect(ok.statusCode, 200);

    await expectLater(
      client.get(Uri.https('evil.attacker.com', '/steal')),
      throwsA(isA<PluginSecurityException>()),
    );
  });

  test('PluginHost rejects undeclared capability calls', () async {
    final host = PluginHost();
    host.register(
      _MockPlugin(
        manifest: const PluginManifest(
          id: 'charts-only',
          name: 'Charts Only',
          version: '1.0.0',
          capabilities: {PluginCapability.chartProvider},
        ),
      ),
    );

    await expectLater(
      host.searchTracks('charts-only', 'aurora'),
      throwsA(isA<PluginSecurityException>()),
    );
  });

  test('PluginHost enforces execution timeout budget', () async {
    final host = PluginHost(callTimeout: const Duration(milliseconds: 30));
    host.register(
      _MockPlugin(
        manifest: const PluginManifest(
          id: 'slow',
          name: 'Slow Plugin',
          version: '1.0.0',
          capabilities: {PluginCapability.contentResolver},
        ),
        delay: const Duration(milliseconds: 200),
        stream: ResolvedStream(url: Uri.parse('https://a.example/s.flac')),
      ),
    );

    await expectLater(
      host.resolveStream('slow', 't1'),
      throwsA(isA<PluginSecurityException>()),
    );
  });

  test('Smart Replace fails over to alternate plugin matching title, artist & duration', () async {
    final host = PluginHost();
    host.register(
      _MockPlugin(
        manifest: const PluginManifest(
          id: 'primary',
          name: 'Primary',
          version: '1.0.0',
          capabilities: {PluginCapability.contentResolver},
        ),
        throwOnResolve: StateError('HTTP 403 Forbidden'),
      ),
    );
    host.register(
      _MockPlugin(
        manifest: const PluginManifest(
          id: 'backup',
          name: 'Backup',
          version: '1.0.0',
          capabilities: {PluginCapability.contentResolver},
        ),
        tracks: const [
          Track(
            id: 'b-1',
            sourceId: 'backup',
            title: 'Night Drive',
            artist: 'Aurora',
            duration: Duration(minutes: 4, seconds: 1),
          ),
        ],
        stream: ResolvedStream(
          url: Uri.parse('https://backup.example/nd.flac'),
        ),
      ),
    );

    final resolved = await host.resolveWithFailover(
      const Track(
        id: 'p-1',
        sourceId: 'primary',
        title: 'Night Drive (Remastered)',
        artist: 'Aurora',
        duration: Duration(minutes: 4),
      ),
    );

    expect(resolved.url.toString(), 'https://backup.example/nd.flac');
  });

  test('OpenSubsonicPlugin searches and builds stream URLs', () async {
    final client = AllowlistedHttpClient(
      allowedDomains: {'navidrome.local'},
      inner: MockClient((req) async {
        expect(req.url.path, '/rest/search3.view');
        return http.Response(
          '{"subsonic-response":{"status":"ok","searchResult3":{"song":[{"id":"s1","title":"Neon","artist":"Aurora","album":"City","duration":240,"bitRate":1411,"suffix":"flac"}]}}}',
          200,
        );
      }),
    );

    final plugin = OpenSubsonicPlugin(
      baseUrl: Uri.parse('https://navidrome.local'),
      username: 'prit',
      token: 'tok',
      salt: 'salt',
      httpClient: client,
    );

    final results = await plugin.searchTracks('Neon');
    expect(results, hasLength(1));
    expect(results.first.title, 'Neon');
    expect(results.first.sourceId, 'opensubsonic');

    final stream = await plugin.resolveStream('s1');
    expect(stream.url.path, '/rest/stream.view');
    expect(stream.url.queryParameters['id'], 's1');
  });

  test('AudiusPlugin searches tracks and resolves stream URLs', () async {
    final client = AllowlistedHttpClient(
      allowedDomains: {'api.audius.co'},
      inner: MockClient((req) async {
        expect(req.url.path, '/v1/tracks/search');
        return http.Response(
          '{"data":[{"id":"aud-1","title":"Midnight Synth","duration":215,"user":{"name":"Nova"},"artwork":{"480x480":"https://api.audius.co/art.jpg"}}]}',
          200,
        );
      }),
    );

    final plugin = AudiusPlugin(httpClient: client);
    final results = await plugin.searchTracks('Midnight');
    expect(results, hasLength(1));
    expect(results.first.id, 'aud-1');
    expect(results.first.sourceId, 'audius');
    expect(results.first.artist, 'Nova');

    final stream = await plugin.resolveStream('aud-1');
    expect(stream.url.toString(), contains('/v1/tracks/aud-1/stream'));
  });

  test(
    'InternetArchivePlugin searches public audio and builds stream URLs',
    () async {
      final client = AllowlistedHttpClient(
        allowedDomains: {'archive.org'},
        inner: MockClient((req) async {
          expect(req.url.host, 'archive.org');
          return http.Response(
            '{"response":{"docs":[{"identifier":"gd77-05-08","title":"Cornell 77","creator":"Grateful Dead"}]}}',
            200,
          );
        }),
      );

      final plugin = InternetArchivePlugin(httpClient: client);
      final results = await plugin.searchTracks('Cornell');
      expect(results, hasLength(1));
      expect(results.first.sourceId, 'internet_archive');
      expect(results.first.title, 'Cornell 77');

      final stream = await plugin.resolveStream('gd77-05-08');
      expect(
        stream.url.toString(),
        contains('archive.org/download/gd77-05-08'),
      );
    },
  );
}
