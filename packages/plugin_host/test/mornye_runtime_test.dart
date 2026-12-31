import 'package:core_domain/core_domain.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:plugin_host/plugin_host.dart';
import 'package:test/test.dart';

typedef _Hook = Future<Object?> Function(List<Object?> args);

final class _FakeJsEngine implements MornyeJsEngine {
  _FakeJsEngine({this.hooks = const {}, this.onLoad});

  final Map<String, _Hook> hooks;
  final Future<void> Function(MornyeHostServices host)? onLoad;
  String? loadedSource;
  MornyeHostServices? host;

  @override
  Future<void> load(String source, MornyeHostServices host) async {
    loadedSource = source;
    this.host = host;
    await onLoad?.call(host);
  }

  @override
  Future<Object?> invoke(String hook, List<Object?> args) async {
    final handler = hooks[hook];
    if (handler == null) {
      return null;
    }
    return handler(args);
  }

  @override
  Future<void> dispose() async {}
}

PluginManifest _amazonManifest() => PluginManifest.fromJson({
  'name': 'amazon',
  'displayName': 'Amazon Music',
  'version': '2.3.21',
  'type': ['metadata_provider', 'download_provider'],
  'permissions': {
    'network': ['cdn.music.test'],
  },
});

MornyeExtensionRuntime _runtime(
  _FakeJsEngine engine, {
  Iterable<String> allowedDomains = const ['cdn.music.test'],
}) => MornyeExtensionRuntime(
  manifest: _amazonManifest(),
  scriptSource: 'registerExtension({});',
  engine: engine,
  httpBridge: SandboxHttpBridge(
    allowedDomains: allowedDomains,
    client: MockClient((_) async => http.Response('{"ok":true}', 200)),
  ),
);

void main() {
  test(
    'MornyeExtensionRuntime maps JS search hooks to domain Tracks',
    () async {
      final engine = _FakeJsEngine(
        hooks: {
          'search': (_) async => [
            {
              'id': 'amzn-1',
              'title': 'Paper Light',
              'artist': 'Mira Vale',
              'album': 'Slow Motion',
              'durationMs': 200000,
              'artworkUrl': 'https://cdn.music.test/art/paper.jpg',
              'isrc': 'US1234567890',
            },
          ],
        },
      );
      final runtime = _runtime(engine);

      final tracks = await runtime.searchTracks('paper light');

      expect(engine.loadedSource, contains('registerExtension'));
      expect(tracks, hasLength(1));
      final track = tracks.single;
      expect(track.id, 'amzn-1');
      expect(track.sourceId, 'amazon');
      expect(track.title, 'Paper Light');
      expect(track.artist, 'Mira Vale');
      expect(track.duration, const Duration(milliseconds: 200000));
      expect(
        track.artworkUri,
        Uri.parse('https://cdn.music.test/art/paper.jpg'),
      );
    },
  );

  test(
    'MornyeExtensionRuntime maps JS stream hooks to ResolvedStream',
    () async {
      final engine = _FakeJsEngine(
        hooks: {
          'getStreamUrl': (args) async {
            expect(args.first, 'amzn-1');
            return {
              'url': 'https://cdn.music.test/audio/paper.flac',
              'headers': {'Referer': 'https://music.amazon.test/'},
              'codec': 'flac',
              'bitrate': 900,
              'sampleRate': 96000,
            };
          },
        },
      );
      final runtime = _runtime(engine);

      final stream = await runtime.resolveStream('amzn-1');

      expect(stream.url, Uri.parse('https://cdn.music.test/audio/paper.flac'));
      expect(stream.headers['Referer'], 'https://music.amazon.test/');
      expect(stream.codec, 'flac');
      expect(stream.bitrateKbps, 900);
      expect(stream.sampleRateHz, 96000);
    },
  );

  test(
    'MornyeExtensionRuntime rejects undeclared domains via host services',
    () async {
      final engine = _FakeJsEngine(
        onLoad: (host) async {
          await host.httpGet('https://evil.attacker.test/steal');
        },
      );
      final runtime = _runtime(engine);

      await expectLater(
        runtime.load(),
        throwsA(isA<PluginSecurityException>()),
      );
    },
  );

  test('MornyeExtensionRuntime host services allow declared domains', () async {
    String? body;
    final engine = _FakeJsEngine(
      onLoad: (host) async {
        body = await host.httpGet('https://cdn.music.test/ping');
      },
    );
    final runtime = _runtime(engine);

    await runtime.load();

    expect(body, '{"ok":true}');
  });

  test(
    'PluginHost can register a MornyeExtensionRuntime as a provider',
    () async {
      final engine = _FakeJsEngine(
        hooks: {
          'getStreamUrl': (_) async => {
            'url': 'https://cdn.music.test/audio/paper.flac',
          },
        },
      );
      final runtime = _runtime(engine);
      final host = PluginHost()..register(runtime);

      final stream = await host.resolveStream('amazon', 'amzn-1');

      expect(stream.url, Uri.parse('https://cdn.music.test/audio/paper.flac'));
    },
  );

  test('MornyeExtensionRuntime lists qualities, selects requested quality, and prefers download hook', () async {
    final engine = _FakeJsEngine(
      hooks: {
        'search': (args) async => [
          {
            'id': 'q-track-1',
            'title': 'Hi-Res Song',
            'artist': 'Studio',
            'durationMs': 240000,
            'format': 'flac',
            'bitrate': 1411,
            'sampleRate': 96000,
          },
        ],
        'getQualities': (args) async => [
          {
            'quality': 'low',
            'url': 'https://cdn.music.test/low.m4a',
            'codec': 'aac',
            'bitrate': 96,
          },
          {
            'quality': 'high',
            'url': 'https://cdn.music.test/high.mp3',
            'codec': 'mp3',
            'bitrate': 320,
          },
          {
            'quality': 'lossless',
            'url': 'https://cdn.music.test/master.flac',
            'codec': 'flac',
            'bitrate': 1411,
            'sampleRate': 96000,
          },
        ],
        'getDownloadUrl': (args) async {
          final requestedQuality = args.length > 1
              ? args[1].toString()
              : 'high';
          return {
            'streams': [
              {
                'quality': 'low',
                'url': 'https://dl.music.test/low.m4a',
                'codec': 'aac',
                'bitrate': 96,
              },
              {
                'quality': 'lossless',
                'url': 'https://dl.music.test/master.flac',
                'codec': 'flac',
                'bitrate': 1411,
                'sampleRate': 96000,
                'headers': {'Authorization': 'Bearer dl-token'},
              },
            ],
            'requested': requestedQuality,
          };
        },
      },
    );

    final runtime = MornyeExtensionRuntime(
      manifest: PluginManifest(
        id: 'mornye-dl',
        name: 'Mornye DL',
        version: '1.0.0',
        capabilities: const {
          PluginCapability.contentResolver,
          PluginCapability.audioSource,
        },
        allowedDomains: const {'cdn.music.test', 'dl.music.test'},
      ),
      scriptSource: '/* stub */',
      engine: engine,
      httpBridge: SandboxHttpBridge(
        allowedDomains: const ['cdn.music.test', 'dl.music.test'],
      ),
    );

    final tracks = await runtime.searchTracks('Hi-Res');
    expect(tracks.single.format, 'flac');
    expect(tracks.single.bitrate, 1411);
    expect(tracks.single.sampleRate, 96000);

    final qualities = await runtime.listAvailableStreams('q-track-1');
    expect(qualities.map((s) => s.quality), [
      AudioQuality.low,
      AudioQuality.high,
      AudioQuality.lossless,
    ]);

    final host = PluginHost()..register(runtime);
    final hostQualities = await host.listStreamsForTrack(tracks.single);
    expect(hostQualities, hasLength(3));

    final dlLossless = await host.resolveDownloadWithFailover(
      tracks.single,
      preferred: AudioQuality.lossless,
    );
    expect(dlLossless.url, Uri.parse('https://dl.music.test/master.flac'));
    expect(dlLossless.codec, 'flac');
    expect(dlLossless.sampleRateHz, 96000);
    expect(dlLossless.headers['Authorization'], 'Bearer dl-token');

    final dlLow = await host.resolveDownloadWithFailover(
      tracks.single,
      preferred: AudioQuality.low,
    );
    expect(dlLow.url, Uri.parse('https://dl.music.test/low.m4a'));
    expect(dlLow.quality, AudioQuality.low);
  });
}
