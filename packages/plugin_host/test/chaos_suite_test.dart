import 'dart:async';
import 'dart:io';

import 'package:core_domain/core_domain.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:plugin_host/plugin_host.dart';
import 'package:test/test.dart';

final class _ChaosAudioPlugin implements MusicProviderPlugin {
  _ChaosAudioPlugin({
    required this.id,
    required this.onResolve,
    this.searchResults = const [],
  });

  final String id;
  final Future<ResolvedStream> Function(String trackId) onResolve;
  final List<Track> searchResults;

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
      searchResults;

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
  test('Chaos suite: HTTP 429 rate-limit + TCP reset + timeout fall over cleanly to healthy mirror', () async {
    final host = PluginHost(callTimeout: const Duration(milliseconds: 120));
    final bridge = SandboxHttpBridge(
      allowedDomains: const [
        'rate.cdn.test',
        'reset.cdn.test',
        'healthy.cdn.test',
      ],
      client: MockClient((request) async {
        if (request.url.host == 'rate.cdn.test') {
          return http.Response('Too Many Requests', 429);
        }
        if (request.url.host == 'reset.cdn.test') {
          throw const SocketException('Connection reset by peer');
        }
        return http.Response('ok', 200);
      }),
    );

    const track = Track(
      id: 'c1',
      title: 'Chaos Track',
      artist: 'Resilient',
      duration: Duration(minutes: 3),
      sourceId: 'chaos.ratelimit',
      isrc: 'CHAOS0000001',
    );

    host.register(
      _ChaosAudioPlugin(
        id: 'chaos.ratelimit',
        onResolve: (_) async {
          await bridge.get('https://rate.cdn.test/1');
          throw StateError('unreachable');
        },
      ),
    );
    host.register(
      _ChaosAudioPlugin(
        id: 'chaos.timeout',
        searchResults: const [
          Track(
            id: 't-slow',
            title: 'Chaos Track',
            artist: 'Resilient',
            duration: Duration(minutes: 3),
            sourceId: 'chaos.timeout',
            isrc: 'CHAOS0000001',
          ),
        ],
        onResolve: (_) async {
          await Future<void>.delayed(const Duration(milliseconds: 300));
          return ResolvedStream(url: Uri.parse('https://reset.cdn.test/never'));
        },
      ),
    );
    host.register(
      _ChaosAudioPlugin(
        id: 'chaos.reset',
        searchResults: const [
          Track(
            id: 't-reset',
            title: 'Chaos Track',
            artist: 'Resilient',
            duration: Duration(minutes: 3),
            sourceId: 'chaos.reset',
            isrc: 'CHAOS0000001',
          ),
        ],
        onResolve: (_) async {
          await bridge.get('https://reset.cdn.test/1');
          throw StateError('unreachable');
        },
      ),
    );
    host.register(
      _ChaosAudioPlugin(
        id: 'chaos.healthy',
        searchResults: const [
          Track(
            id: 't-ok',
            title: 'Chaos Track',
            artist: 'Resilient',
            duration: Duration(minutes: 3),
            sourceId: 'chaos.healthy',
            isrc: 'CHAOS0000001',
          ),
        ],
        onResolve: (_) async {
          await bridge.get('https://healthy.cdn.test/ok');
          return ResolvedStream(
            url: Uri.parse('https://healthy.cdn.test/stream.opus'),
            protocol: StreamProtocol.hls,
          );
        },
      ),
    );

    host.setPriorityOrder([
      'chaos.ratelimit',
      'chaos.timeout',
      'chaos.reset',
      'chaos.healthy',
    ]);

    final resolved = await host.resolveWithFailover(track);
    expect(resolved.url, Uri.parse('https://healthy.cdn.test/stream.opus'));
    expect(resolved.protocol, StreamProtocol.hls);
  });
}
