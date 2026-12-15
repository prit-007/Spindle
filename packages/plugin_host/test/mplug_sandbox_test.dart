import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:core_domain/core_domain.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:plugin_host/plugin_host.dart';
import 'package:test/test.dart';

Uint8List _buildStoredZip(Map<String, List<int>> entries) {
  final builder = BytesBuilder();
  for (final entry in entries.entries) {
    final nameBytes = utf8.encode(entry.key);
    final payload = entry.value;
    final header = ByteData(30);
    header.setUint32(0, 0x04034b50, Endian.little);
    header.setUint16(4, 20, Endian.little);
    header.setUint16(8, 0, Endian.little); // Stored
    header.setUint32(18, payload.length, Endian.little);
    header.setUint32(22, payload.length, Endian.little);
    header.setUint16(26, nameBytes.length, Endian.little);
    builder.add(header.buffer.asUint8List());
    builder.add(nameBytes);
    builder.add(payload);
  }
  return builder.toBytes();
}

final class _FakeMetadataOnlyPlugin implements MusicProviderPlugin {
  @override
  PluginManifest get manifest => const PluginManifest(
    id: 'meta.catalog',
    name: 'Catalog Metadata',
    version: '1.0.0',
    isExternal: true,
    capabilities: {PluginCapability.metadataProvider},
  );

  @override
  Future<List<Track>> searchTracks(String query, {int limit = 25}) async =>
      const [
        Track(
          id: 'meta-1',
          title: 'Nani Hi Nanna',
          artist: 'Hesham Abdul Wahab',
          duration: Duration(minutes: 3, seconds: 45),
          sourceId: 'meta.catalog',
          isrc: 'IN1234567890',
        ),
      ];

  @override
  Future<ResolvedStream> resolveStream(
    String providerTrackId, {
    AudioQuality preferred = AudioQuality.high,
  }) => throw UnimplementedError();

  @override
  Future<LyricsPayload?> fetchLyrics(Track track) async => null;

  @override
  Future<List<Track>> fetchChartOrFeed(String feedId) async => const [];
}

final class _FakeAudioSourcePlugin implements MusicProviderPlugin {
  _FakeAudioSourcePlugin({
    required this.id,
    required this.onResolve,
    this.tracks = const [],
  });

  final String id;
  final Future<ResolvedStream> Function(String trackId) onResolve;
  final List<Track> tracks;

  @override
  PluginManifest get manifest => PluginManifest(
    id: id,
    name: id,
    version: '1.0.0',
    isExternal: true,
    capabilities: const {PluginCapability.audioSource},
  );

  @override
  Future<List<Track>> searchTracks(String query, {int limit = 25}) async =>
      tracks;

  @override
  Future<ResolvedStream> resolveStream(
    String providerTrackId, {
    AudioQuality preferred = AudioQuality.high,
  }) => onResolve(providerTrackId);

  @override
  Future<LyricsPayload?> fetchLyrics(Track track) async => null;

  @override
  Future<List<Track>> fetchChartOrFeed(String feedId) async => const [];
}

void main() {
  test('PluginRepositoryClient parses Mornye registry.json with checksum and configSchema', () async {
    final client = MockClient((request) async {
      return http.Response(
        jsonEncode({
          'repoName': 'Community Audio Extensions',
          'plugins': [
            {
              'id': 'community.jiosaavn',
              'name': 'JioSaavn Audio',
              'version': '1.0.0',
              'capabilities': [
                'metadataProvider',
                'audioSource',
                'searchSuggestions',
              ],
              'allowedDomains': ['www.jiosaavn.com', 'aac.saavncdn.com'],
              'downloadUrl':
                  'https://example.org/releases/jiosaavn-1.0.0.mplug',
              'sha256': 'E3B0C44298FC1C149AFBF4C8996FB92427AE41E4649B934CA495991B7852B855',
              'configSchema': [
                {
                  'key': 'quality',
                  'label': 'Stream Bitrate',
                  'type': 'select',
                  'defaultValue': '320',
                  'options': ['320', '160', '96'],
                },
              ],
            },
          ],
        }),
        200,
      );
    });

    final repoClient = PluginRepositoryClient(httpClient: client);
    final result = await repoClient.fetchCatalog(
      Uri.parse('https://example.org/registry.json'),
    );

    expect(result.repo.name, 'Community Audio Extensions');
    expect(result.items, hasLength(1));
    final item = result.items.first;
    expect(item.manifest.capabilities, {
      PluginCapability.metadataProvider,
      PluginCapability.audioSource,
      PluginCapability.searchSuggestionProvider,
    });
    expect(item.manifest.configSchema.single.key, 'quality');
    expect(item.manifest.configSchema.single.options, ['320', '160', '96']);
    expect(
      item.downloadUrl,
      Uri.parse('https://example.org/releases/jiosaavn-1.0.0.mplug'),
    );
    expect(
      item.sha256,
      'e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855',
    );
  });

  test('PluginRepositoryClient resolves GitHub tree/main/extensions directory URLs (Mornye)', () async {
    final client = MockClient((request) async {
      if (request.url.host == 'api.github.com') {
        return http.Response(
          jsonEncode([
            {
              'name': 'jiosaavn.sflx',
              'type': 'file',
              'download_url': 'https://raw.githubusercontent.com/mornyeapp/Mornye-Extension/main/extensions/jiosaavn.sflx',
            },
            {
              'name': 'ytmusic',
              'type': 'dir',
              'html_url': 'https://github.com/mornyeapp/Mornye-Extension/tree/main/extensions/ytmusic',
            },
          ]),
          200,
        );
      }
      return http.Response('Not found', 404);
    });

    final repoClient = PluginRepositoryClient(httpClient: client);
    final result = await repoClient.fetchCatalog(
      Uri.parse(
        'https://github.com/mornyeapp/Mornye-Extension/tree/main/extensions',
      ),
    );

    expect(result.repo.name, 'mornyeapp/Mornye-Extension');
    expect(result.items, hasLength(2));
    expect(result.items.first.manifest.name, 'Jiosaavn');
    expect(
      result.items.first.downloadUrl.toString(),
      contains('jiosaavn.sflx'),
    );
  });

  test('PluginArchiveInstaller installs Mornye .sflx archive with extension.json and index.js', () {
    final tempDir = Directory.systemTemp.createTempSync('sflx_test_');
    addTearDown(() => tempDir.deleteSync(recursive: true));

    final zipBytes = _buildStoredZip({
      'extension.json': utf8.encode(
        jsonEncode({
          'name': 'Mornye JioSaavn',
          'version': '1.2.0',
          'capabilities': ['audio', 'metadata'],
        }),
      ),
      'index.js': utf8.encode('function search(q) { return []; }'),
    });

    final installer = PluginArchiveInstaller();
    final bundle = installer.installFromBytes(
      archiveBytes: zipBytes,
      installRoot: tempDir,
    );

    expect(bundle.manifest.id, 'ext.mornye_jiosaavn');
    expect(bundle.manifest.capabilities, {
      PluginCapability.audioSource,
      PluginCapability.metadataProvider,
    });
    expect(File(bundle.entrypointPath).existsSync(), isTrue);
  });

  test(
    'PluginArchiveInstaller verifies SHA-256 and extracts .mplug bundle',
    () async {
      final tempDir = Directory.systemTemp.createTempSync('mplug_test_');
      addTearDown(() => tempDir.deleteSync(recursive: true));

      final zipBytes = _buildStoredZip({
        'manifest.json': utf8.encode(
          jsonEncode({
            'id': 'community.jiosaavn',
            'name': 'JioSaavn Audio',
            'version': '1.0.0',
            'capabilities': ['metadataProvider', 'audioSource'],
            'allowedDomains': ['www.jiosaavn.com', 'aac.saavncdn.com'],
          }),
        ),
        'main.js': utf8.encode(
          'export function resolveStream(id) { return {}; }',
        ),
        'icon.png': [137, 80, 78, 71],
      });
      final expectedSha = PluginArchiveInstaller.computeSha256(zipBytes);

      final client = MockClient(
        (_) async => http.Response.bytes(zipBytes, 200),
      );
      final installer = PluginArchiveInstaller(httpClient: client);

      final bundle = await installer.installFromUrl(
        downloadUrl: Uri.parse('https://example.org/jiosaavn.mplug'),
        expectedSha256: expectedSha,
        installRoot: tempDir,
      );
      expect(bundle.manifest.id, 'community.jiosaavn');
      expect(File(bundle.entrypointPath).existsSync(), isTrue);
      expect(File(bundle.iconPath!).existsSync(), isTrue);

      expect(
        () => installer.installFromBytes(
          archiveBytes: zipBytes,
          expectedSha256: 'deadbeef',
          installRoot: tempDir,
        ),
        throwsA(isA<PluginSecurityException>()),
      );
    },
  );

  test(
    'SandboxHttpBridge enforces allowedDomains and surfaces 403 errors',
    () async {
      final mockClient = MockClient((request) async {
        if (request.url.path == '/expired') {
          return http.Response('Forbidden', 403);
        }
        return http.Response('{"ok":true}', 200);
      });
      final bridge = SandboxHttpBridge(
        allowedDomains: const ['aac.saavncdn.com'],
        client: mockClient,
      );

      expect(
        () => bridge.get('https://evil.example.net/steal'),
        throwsA(isA<PluginSecurityException>()),
      );
      expect(
        () => bridge.get('https://aac.saavncdn.com/expired'),
        throwsA(
          isA<PluginNetworkException>().having(
            (e) => e.statusCode,
            'statusCode',
            403,
          ),
        ),
      );
      final body = await bridge.get('https://sub.aac.saavncdn.com/stream.json');
      expect(body, '{"ok":true}');
    },
  );

  test('PluginHost decouples metadataProvider from priority audioSource and fails over on 403', () async {
    final host = PluginHost();
    final bridge = SandboxHttpBridge(
      allowedDomains: const ['primary.audio.test', 'backup.audio.test'],
      client: MockClient((request) async {
        if (request.url.host == 'primary.audio.test') {
          return http.Response('Expired', 403);
        }
        return http.Response(
          jsonEncode({
            'url': 'https://backup.audio.test/stream/123.aac',
            'headers': {'User-Agent': 'MusicPlayer/1.0'},
          }),
          200,
        );
      }),
    );

    host.register(_FakeMetadataOnlyPlugin());
    host.register(
      _FakeAudioSourcePlugin(
        id: 'audio.primary',
        tracks: const [
          Track(
            id: 'p-1',
            title: 'Unrelated Title',
            artist: 'Hesham Abdul Wahab',
            sourceId: 'audio.primary',
            isrc: 'IN1234567890',
          ),
        ],
        onResolve: (_) async {
          await bridge.get('https://primary.audio.test/expired');
          throw StateError('unreachable');
        },
      ),
    );
    host.register(
      _FakeAudioSourcePlugin(
        id: 'audio.backup',
        tracks: const [
          Track(
            id: 'b-99',
            title: 'Different Regional Title',
            artist: 'Hesham',
            sourceId: 'audio.backup',
            isrc: 'IN1234567890',
          ),
        ],
        onResolve: (id) async {
          final raw = await bridge.get('https://backup.audio.test/resolve/$id');
          final json = jsonDecode(raw) as Map<String, dynamic>;
          return ResolvedStream(
            url: Uri.parse(json['url'] as String),
            headers: (json['headers'] as Map<String, dynamic>).map(
              (k, v) => MapEntry(k, v.toString()),
            ),
          );
        },
      ),
    );
    host.setPriorityOrder(['audio.primary', 'audio.backup', 'meta.catalog']);

    final catalogResults = await host.searchAll('Nani Hi Nanna');
    expect(catalogResults, hasLength(1));

    final resolved = await host.resolveWithFailover(catalogResults.first);
    expect(resolved.url, Uri.parse('https://backup.audio.test/stream/123.aac'));
    expect(resolved.headers['User-Agent'], 'MusicPlayer/1.0');
  });

  test(
    'SandboxExternalPlugin wraps InstalledMplugBundle with SandboxHttpBridge',
    () async {
      final tempDir = Directory.systemTemp.createTempSync('mplug_ext_');
      addTearDown(() => tempDir.deleteSync(recursive: true));

      final zipBytes = _buildStoredZip({
        'manifest.json': utf8.encode(
          jsonEncode({
            'id': 'community.jiosaavn',
            'name': 'JioSaavn Audio',
            'version': '1.0.0',
            'capabilities': ['metadataProvider', 'audioSource'],
            'allowedDomains': ['aac.saavncdn.com'],
          }),
        ),
        'main.js': utf8.encode('// js'),
      });
      final installer = PluginArchiveInstaller();
      final bundle = installer.installFromBytes(
        archiveBytes: zipBytes,
        installRoot: tempDir,
      );

      final plugin = SandboxExternalPlugin(
        bundle: bundle,
        httpBridge: SandboxHttpBridge(
          allowedDomains: bundle.manifest.allowedDomains,
          client: MockClient(
            (_) async =>
                http.Response('{"url":"https://aac.saavncdn.com/1.aac"}', 200),
          ),
        ),
        onResolve: (bridge, config, id, preferred) async {
          final raw = await bridge.get('https://aac.saavncdn.com/resolve/$id');
          final data = jsonDecode(raw) as Map<String, dynamic>;
          return ResolvedStream(url: Uri.parse(data['url'] as String));
        },
      );

      final host = PluginHost()..register(plugin);
      final stream = await host.resolveStream('community.jiosaavn', 'track-1');
      expect(stream.url, Uri.parse('https://aac.saavncdn.com/1.aac'));
    },
  );

  test(
    'LocalStreamProxy serves decrypted/stitched ranges with HTTP 206',
    () async {
      final proxy = LocalStreamProxy();
      addTearDown(proxy.dispose);

      final payload = utf8.encode('0123456789ABCDEF');
      final proxyUrl = await proxy.registerStream(
        'dec-1',
        ProxiedStreamSource(
          totalBytes: payload.length,
          contentType: 'audio/aac',
          readRange: (start, endExclusive) async =>
              payload.sublist(start, endExclusive),
        ),
      );

      final client = http.Client();
      addTearDown(client.close);

      final partial = await client.get(
        proxyUrl,
        headers: {'Range': 'bytes=4-9'},
      );
      expect(partial.statusCode, 206);
      expect(partial.headers['accept-ranges'], 'bytes');
      expect(partial.headers['content-range'], 'bytes 4-9/16');
      expect(partial.body, '456789');

      final missing = await client.get(
        proxyUrl.replace(path: '/proxy/unknown'),
      );
      expect(missing.statusCode, 404);
    },
  );
}
