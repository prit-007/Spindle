import 'dart:io';

import 'package:core_data/core_data.dart';
import 'package:core_domain/core_domain.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:test/test.dart';

import 'helpers.dart';

void main() {
  late AppDatabase db;
  late DriftLibraryRepository libraryRepo;
  late Directory tempRoot;

  setUp(() async {
    db = openMemoryDb();
    libraryRepo = DriftLibraryRepository(db);
    tempRoot = await Directory.systemTemp.createTemp('preload_cache_test_');
  });

  tearDown(() async {
    await db.close();
    if (await tempRoot.exists()) {
      await tempRoot.delete(recursive: true);
    }
  });

  test('AudioPreloadCache respects Wi-Fi gate and DownloadManager promotes cached file + .lrc without re-downloading', () async {
    var wifiConnected = false;
    var resolveCalls = 0;

    final mockClient = MockClient(
      (req) async => http.Response('fake-opus-audio-bytes', 200),
    );
    final cache = AudioPreloadCache(
      cacheDir: Directory('${tempRoot.path}/preload'),
      resolveStream: (track) async {
        resolveCalls++;
        return ResolvedStream(
          url: Uri.parse('https://cdn.example/${track.id}.opus'),
          codec: 'opus',
        );
      },
      shouldPreload: () async => wifiConnected,
      httpClient: mockClient,
    );

    final upcoming = [
      Track(
        id: 'local_1',
        sourceId: 'local',
        title: 'Local',
        artist: 'A',
        uri: Uri.file('/music/local.flac'),
      ),
      const Track(
        id: 'yt_1',
        sourceId: 'yt_music',
        title: 'Online One',
        artist: 'Artist B',
        album: 'Album B',
      ),
      const Track(
        id: 'yt_2',
        sourceId: 'yt_music',
        title: 'Online Two',
        artist: 'Artist C',
      ),
    ];

    // Blocked when Wi-Fi gate returns false.
    await cache.preloadUpcoming(upcoming, maxTracks: 2);
    expect(resolveCalls, 0);
    expect(cache.cachedAudioFor('yt_1'), isNull);

    // Allowed when Wi-Fi gate returns true.
    wifiConnected = true;
    await cache.preloadUpcoming(
      upcoming,
      maxTracks: 2,
      lrcForTrack: (t) => t.id == 'yt_1' ? '[00:01.00]Hello' : null,
    );
    expect(resolveCalls, 2);
    final cachedEntry = cache.cachedAudioFor('yt_1');
    expect(cachedEntry, isNotNull);
    expect(await cachedEntry!.audioFile.exists(), isTrue);
    expect(await cachedEntry.lrcFile!.exists(), isTrue);

    // DownloadManager promotes cached file + .lrc with zero extra resolves!
    final manager = DownloadManager(
      resolveStream: (_) async {
        fail('Should promote from AudioPreloadCache without re-resolving');
      },
      libraryRepository: libraryRepo,
      downloadsDir: Directory('${tempRoot.path}/downloads'),
      preloadCache: cache,
      httpClient: mockClient,
    );
    addTearDown(manager.dispose);

    final state = await manager.download(upcoming[1]);
    expect(state.status, DownloadStatus.completed);
    expect(state.filePath, isNotNull);
    expect(await File(state.filePath!).exists(), isTrue);
    final promotedLrc = File(
      state.filePath!.replaceAll(RegExp(r'\.[^.]+$'), '.lrc'),
    );
    expect(await promotedLrc.exists(), isTrue);
    expect(await promotedLrc.readAsString(), '[00:01.00]Hello');

    final dbTracks = await libraryRepo.allTracks();
    expect(dbTracks.map((t) => t.id), contains('yt_1'));
    cache.dispose();
  });
}
