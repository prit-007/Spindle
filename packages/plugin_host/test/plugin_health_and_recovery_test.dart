import 'package:core_domain/core_domain.dart';
import 'package:plugin_host/plugin_host.dart';
import 'package:test/test.dart';

final class _CountingPlugin implements MusicProviderPlugin {
  _CountingPlugin({
    required this.id,
    this.failResolveCount = 0,
    this.failWith,
    this.searchResults = const [],
  });

  final String id;
  final int failResolveCount;
  final Object? failWith;
  final List<Track> searchResults;
  int resolveCalls = 0;

  @override
  PluginManifest get manifest => PluginManifest(
    id: id,
    name: id,
    version: '1.0.0',
    capabilities: const {
      PluginCapability.contentResolver,
      PluginCapability.audioSource,
      PluginCapability.metadataProvider,
    },
  );

  @override
  Future<List<Track>> searchTracks(String query, {int limit = 25}) async =>
      searchResults.take(limit).toList();

  @override
  Future<ResolvedStream> resolveStream(
    String providerTrackId, {
    AudioQuality preferred = AudioQuality.high,
  }) async {
    resolveCalls++;
    if (resolveCalls <= failResolveCount) {
      throw failWith ??
          const PluginNetworkException('transient timeout', statusCode: 504);
    }
    return ResolvedStream(
      url: Uri.parse('https://example.com/$id/$providerTrackId.flac'),
      quality: preferred,
      codec: 'flac',
    );
  }

  @override
  Future<LyricsPayload?> fetchLyrics(Track track) async => null;

  @override
  Future<List<Track>> fetchChartOrFeed(String feedId) async => const [];
}

void main() {
  test(
    'PluginHealthCounter tracks per-plugin success/failure without track data',
    () {
      final counter = PluginHealthCounter();
      counter.recordSuccess('subsonic');
      counter.recordSuccess('subsonic');
      counter.recordFailure('subsonic', category: FailureCategory.rateLimit);

      final stats = counter.statsFor('subsonic');
      expect(stats.successes, 2);
      expect(stats.failures, 1);
      expect(stats.lastFailure, FailureCategory.rateLimit);
      expect(counter.formatSummary(), contains('subsonic: 2 ok / 1 fail'));
    },
  );

  test('PluginHost retries transient primary failure within RecoveryBudget and records health', () async {
    final host = PluginHost();
    final primary = _CountingPlugin(
      id: 'primary',
      failResolveCount: 1,
      failWith: const PluginNetworkException('timeout', statusCode: 504),
    );
    host.register(primary);

    final track = Track(
      id: 't1',
      title: 'Midnight',
      artist: 'Artist',
      album: 'Album',
      duration: const Duration(minutes: 3),
      sourceId: 'primary',
    );

    final resolved = await host.resolveWithFailover(track);
    expect(resolved.url.toString(), contains('primary/t1'));
    expect(primary.resolveCalls, 2);
    expect(host.healthCounter.statsFor('primary').failures, 1);
    expect(host.healthCounter.statsFor('primary').successes, 1);
  });

  test('PluginHost aborts failover when RecoveryBudget is exhausted', () async {
    final host = PluginHost();
    final primary = _CountingPlugin(
      id: 'primary',
      failResolveCount: 5,
      failWith: const PluginNetworkException('forbidden', statusCode: 403),
    );
    final backup = _CountingPlugin(
      id: 'backup',
      searchResults: const [
        Track(
          id: 'b1',
          title: 'Midnight',
          artist: 'Artist',
          album: 'Album',
          duration: Duration(minutes: 3),
          sourceId: 'backup',
        ),
      ],
    );
    host
      ..register(primary)
      ..register(backup);

    final track = const Track(
      id: 't1',
      title: 'Midnight',
      artist: 'Artist',
      album: 'Album',
      duration: Duration(minutes: 3),
      sourceId: 'primary',
    );

    await expectLater(
      host.resolveWithFailover(
        track,
        budget: const RecoveryBudget(maxAttempts: 1),
      ),
      throwsA(isA<PluginSecurityException>()),
    );
    expect(backup.resolveCalls, 0);
  });

  test(
    'LocalStreamProxy.seekPrerollStart backs off ~10s for non-zero resume',
    () {
      expect(
        LocalStreamProxy.seekPrerollStart(const Duration(seconds: 42)),
        const Duration(seconds: 32),
      );
      expect(
        LocalStreamProxy.seekPrerollStart(const Duration(seconds: 5)),
        Duration.zero,
      );
      expect(LocalStreamProxy.seekPrerollStart(Duration.zero), Duration.zero);
    },
  );
}
