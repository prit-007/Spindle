import 'dart:async';

import 'package:core_domain/core_domain.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:local_ai/local_ai.dart';

import 'package:app_ui/src/player_controller.dart';

final class _FakeEngine implements AudioEngine {
  final _states = StreamController<PlaybackSnapshot>.broadcast(sync: true);
  PlaybackSnapshot _current = const PlaybackSnapshot.idle();
  DspProfile? lastDspProfile;
  String? lastAudioDevice;
  List<AudioSourceItem> lastQueue = const [];
  int lastInitialIndex = -1;

  @override
  Stream<PlaybackSnapshot> get stateStream => _states.stream;

  @override
  PlaybackSnapshot get currentState => _current;

  void emit(PlaybackSnapshot snapshot) {
    _current = snapshot;
    _states.add(snapshot);
  }

  @override
  Future<void> loadQueue(
    List<AudioSourceItem> items, {
    int initialIndex = 0,
    Duration startAt = Duration.zero,
  }) async {
    lastQueue = items;
    lastInitialIndex = initialIndex;
    if (items.isNotEmpty) {
      emit(
        PlaybackSnapshot(
          trackId: items[initialIndex].trackId,
          status: PlaybackStatus.loading,
          position: startAt,
        ),
      );
    }
  }

  @override
  Future<void> play() async {
    emit(_current.copyWith(status: PlaybackStatus.playing));
  }

  @override
  Future<void> pause() async {
    emit(_current.copyWith(status: PlaybackStatus.paused));
  }

  @override
  Future<void> stop() async => emit(const PlaybackSnapshot.idle());

  @override
  Future<void> skipToNext({
    bool automatic = true,
    RepeatMode repeatMode = RepeatMode.off,
  }) async {}

  @override
  Future<void> skipToPrevious() async {}

  @override
  Future<void> seek(Duration position) async {
    emit(_current.copyWith(position: position));
  }

  @override
  Future<void> setDspChain(DspProfile profile) async {
    lastDspProfile = profile;
  }

  @override
  Future<void> setAudioOutputDevice(String? deviceId) async {
    lastAudioDevice = deviceId;
  }

  @override
  Future<void> setVolume(double volume) async {}

  @override
  Future<void> dispose() => _states.close();
}

final class _MemoryQueueRepo implements QueueRepository {
  PersistedQueue? _stored;

  @override
  Future<void> clear() async => _stored = null;

  @override
  Future<PersistedQueue?> read() async => _stored;

  @override
  Future<void> write(PersistedQueue queue) async => _stored = queue;
}

final class _FakeLibraryRepo implements LibraryRepository {
  String? lastQuery;
  List<Track> results = const [];

  @override
  Future<List<Track>> allTracks() async => results;

  @override
  Future<void> removeTrack(String trackId) async {}

  @override
  Future<void> updateTrackDuration(String trackId, Duration duration) async {}

  @override
  Future<List<Track>> search(String query, {int limit = 50}) async {
    lastQuery = query;
    return results;
  }

  @override
  Future<void> upsertTracks(Iterable<Track> tracks) async {}
}

void main() {
  test('starts on the first demo track with playback paused', () {
    final controller = PlayerController();
    addTearDown(controller.dispose);

    expect(controller.currentTrack?.id, '1');
    expect(controller.queue.length, PlayerController.demoLibrary.length);
    expect(controller.isPlaying, isFalse);
  });

  test('togglePlay flips playback status and queue changes preserve it', () {
    final controller = PlayerController();
    addTearDown(controller.dispose);

    controller.togglePlay();
    expect(controller.isPlaying, isTrue);

    controller.next();
    expect(controller.currentTrack?.id, '2');
    expect(controller.isPlaying, isTrue);

    controller.previous();
    expect(controller.currentTrack?.id, '1');
    expect(controller.isPlaying, isTrue);
  });

  test('playAt selects a track and notifies listeners', () {
    final controller = PlayerController();
    addTearDown(controller.dispose);
    var notifications = 0;
    controller.addListener(() => notifications++);

    controller.playAt(3);

    expect(controller.currentTrack?.id, '4');
    expect(notifications, 1);
  });

  test(
    'playLibraryTrack loads the full library queue at the selected index',
    () async {
      final controller = PlayerController();
      addTearDown(controller.dispose);

      await controller.playLibraryTrack(2);

      expect(controller.queue.length, PlayerController.demoLibrary.length);
      expect(controller.queue.currentIndex, 2);
      expect(controller.currentTrack?.id, '3');
    },
  );

  test('toggleShuffle and cycleRepeatMode update queue state', () {
    final controller = PlayerController();
    addTearDown(controller.dispose);

    expect(controller.shuffleEnabled, isFalse);
    expect(controller.repeatMode, RepeatMode.off);

    controller.toggleShuffle();
    expect(controller.shuffleEnabled, isTrue);

    controller.cycleRepeatMode();
    expect(controller.repeatMode, RepeatMode.all);
    controller.cycleRepeatMode();
    expect(controller.repeatMode, RepeatMode.one);
    controller.cycleRepeatMode();
    expect(controller.repeatMode, RepeatMode.off);
  });

  test(
    'searchLibrary filters by title, artist, or album case-insensitively',
    () {
      final controller = PlayerController();
      addTearDown(controller.dispose);

      expect(
        controller.searchLibrary('').length,
        PlayerController.demoLibrary.length,
      );
      expect(controller.searchLibrary('harbour').map((t) => t.id), ['3']);
      expect(controller.searchLibrary('neon').map((t) => t.id), ['1']);
      expect(controller.searchLibrary('nonexistent'), isEmpty);
    },
  );

  test(
    'engine stateStream updates notify PlayerController listeners',
    () async {
      final engine = _FakeEngine();
      final coordinator = PlaybackCoordinator(
        engine: engine,
        queueRepository: _MemoryQueueRepo(),
      );
      final controller = PlayerController(coordinator: coordinator);
      addTearDown(() async {
        controller.dispose();
        await coordinator.dispose(disposeEngine: true);
      });

      var notifications = 0;
      controller.addListener(() => notifications++);

      engine.emit(
        const PlaybackSnapshot(
          trackId: '1',
          status: PlaybackStatus.playing,
          position: Duration(seconds: 42),
          duration: Duration(minutes: 4),
        ),
      );

      expect(controller.playback.position, const Duration(seconds: 42));
      expect(controller.isPlaying, isTrue);
      expect(notifications, greaterThanOrEqualTo(1));
    },
  );

  test(
    'DSP and audio device controls update state and forward to engine',
    () async {
      final engine = _FakeEngine();
      final coordinator = PlaybackCoordinator(
        engine: engine,
        queueRepository: _MemoryQueueRepo(),
      );
      final controller = PlayerController(coordinator: coordinator);
      addTearDown(() async {
        controller.dispose();
        await coordinator.dispose(disposeEngine: true);
      });

      await controller.applyEqPreset(EqPreset.bassBoost);
      expect(controller.selectedPreset, EqPreset.bassBoost);
      expect(engine.lastDspProfile?.eqBands.first.gainDb, greaterThan(0));

      await controller.setEqBandGain(0, 3.0);
      expect(controller.selectedPreset, isNull);
      expect(controller.dspProfile.eqBands[0].gainDb, 3.0);

      await controller.setPlaybackSpeed(1.25);
      expect(controller.dspProfile.playbackSpeed, 1.25);

      await controller.setLoudnessNormalization(true);
      expect(controller.dspProfile.loudnessNormalization, isTrue);

      await controller.setAudioOutputDevice('alsa/default');
      expect(controller.audioOutputDevice, 'alsa/default');
      expect(engine.lastAudioDevice, 'alsa/default');
    },
  );

  test(
    'searchLibraryAsync delegates non-empty queries to LibraryRepository',
    () async {
      final libraryRepo = _FakeLibraryRepo()
        ..results = [Track(id: 'fts-1', title: 'FTS Match', artist: 'Artist')];
      final controller = PlayerController(libraryRepository: libraryRepo);
      addTearDown(controller.dispose);

      final matches = await controller.searchLibraryAsync('fts');
      expect(libraryRepo.lastQuery, 'fts');
      expect(matches.map((t) => t.id), ['fts-1']);

      final emptyMatches = await controller.searchLibraryAsync('   ');
      expect(emptyMatches.length, PlayerController.demoLibrary.length);
    },
  );

  test('tracks recentlyPlayed and supports librarySortMode', () async {
    final controller = PlayerController();
    addTearDown(controller.dispose);

    expect(controller.recentlyPlayed, isEmpty);
    await controller.playLibraryTrack(2);
    expect(controller.recentlyPlayed.first.id, '3');

    controller.setLibrarySortMode(LibrarySortMode.artist);
    final byArtist = controller.sortedLibraryTracks;
    expect(byArtist.first.artist, 'Aurora');

    controller.setLibrarySortMode(LibrarySortMode.title);
    final byTitle = controller.sortedLibraryTracks;
    expect(byTitle.first.title, 'Afterimage');
  });

  test('nudgeLyricOffset and resetLyricOffset adjust lyric sync offset', () {
    final controller = PlayerController();
    addTearDown(controller.dispose);

    expect(controller.lyricOffset, Duration.zero);
    controller.nudgeLyricOffset(const Duration(milliseconds: 100));
    expect(controller.lyricOffset, const Duration(milliseconds: 100));
    controller.nudgeLyricOffset(const Duration(milliseconds: -250));
    expect(controller.lyricOffset, const Duration(milliseconds: -150));
    controller.resetLyricOffset();
    expect(controller.lyricOffset, Duration.zero);
  });

  test('moveQueueItem reorders queue items', () {
    final controller = PlayerController();
    addTearDown(controller.dispose);

    expect(controller.queue.tracks.map((t) => t.id).take(3), ['1', '2', '3']);
    controller.moveQueueItem(0, 2);
    expect(controller.queue.tracks.map((t) => t.id).take(3), ['2', '3', '1']);
  });

  test(
    'startRadio queues recommended tracks after seed and tracks mostPlayed',
    () async {
      final tracks = [
        const Track(id: 's1', title: 'Seed', artist: 'Aurora', genre: 'Synth'),
        const Track(
          id: 'c1',
          title: 'Recent Hit',
          artist: 'Aurora',
          genre: 'Synth',
        ),
        const Track(id: 'c2', title: 'Other', artist: 'Other', genre: 'Jazz'),
        const Track(
          id: 'c3',
          title: 'Related',
          artist: 'Aurora',
          genre: 'Synth',
        ),
      ];
      final controller = PlayerController(
        tracks: tracks,
        libraryTracks: tracks,
      );
      addTearDown(controller.dispose);

      await controller.playLibraryTrack(1);
      await controller.playLibraryTrack(1);
      expect(controller.mostPlayedTracks.first.id, 'c1');

      await controller.startRadio(seed: tracks.first);
      expect(controller.queue.tracks.first.id, 's1');
      expect(controller.queue.tracks.length, greaterThan(1));
      expect(controller.queue.tracks[1].id, 'c3');
    },
  );

  test('getListeningStats computes aggregates from play history', () async {
    final controller = PlayerController();
    addTearDown(controller.dispose);

    // Play a track 3 times via _recordRecentlyPlayed (internal path)
    // Use playLibraryTrack which records plays
    await controller.playLibraryTrack(0);
    await controller.playLibraryTrack(0);
    await controller.playLibraryTrack(1);

    final stats = await controller.getListeningStats();

    expect(stats.totalPlays, greaterThanOrEqualTo(3));
    expect(stats.hasHistory, isTrue);
    expect(stats.uniqueTracks, greaterThanOrEqualTo(1));
    expect(stats.uniqueArtists, greaterThanOrEqualTo(1));
    expect(stats.topTracks.isNotEmpty, isTrue);
    expect(stats.topArtists.isNotEmpty, isTrue);
    expect(stats.averageMinutesPerPlay, greaterThanOrEqualTo(0.0));
    expect(stats.firstPlayAt, isNotNull);
    expect(stats.lastPlayAt, isNotNull);
  });

  test(
    'plugin callbacks expose plugin list, toggle, and Smart Replace',
    () async {
      var toggledId = '';
      var toggledValue = false;
      var smartReplace = true;
      String? configuredUrl;

      final controller = PlayerController(
        pluginsProvider: () => const [
          (
            manifest: PluginManifest(
              id: 'local',
              name: 'Local Library',
              version: '1.0.0',
              capabilities: {PluginCapability.contentResolver},
            ),
            enabled: true,
          ),
        ],
        onTogglePlugin: (id, enabled) {
          toggledId = id;
          toggledValue = enabled;
        },
        initialSmartReplaceEnabled: smartReplace,
        onToggleSmartReplace: (enabled) => smartReplace = enabled,
        onConfigureOpenSubsonic:
            ({
              required String baseUrl,
              required String username,
              required String token,
              required String salt,
            }) async {
              configuredUrl = baseUrl;
            },
      );
      addTearDown(controller.dispose);

      expect(controller.plugins, hasLength(1));
      controller.togglePlugin('local', false);
      expect(toggledId, 'local');
      expect(toggledValue, isFalse);

      controller.toggleSmartReplace(false);
      expect(controller.smartReplaceEnabled, isFalse);
      expect(smartReplace, isFalse);

      await controller.configureOpenSubsonic(
        baseUrl: 'https://navidrome.example',
        username: 'prit',
        token: 'tok',
        salt: 'salt',
      );
      expect(configuredUrl, 'https://navidrome.example');
    },
  );

  test('pure position ticks update playbackListenable without rebuilding full controller listeners', () async {
    final engine = _FakeEngine();
    final coordinator = PlaybackCoordinator(
      engine: engine,
      queueRepository: _MemoryQueueRepo(),
    );
    final controller = PlayerController(coordinator: coordinator);
    addTearDown(() async {
      controller.dispose();
      await coordinator.dispose(disposeEngine: true);
    });

    engine.emit(
      const PlaybackSnapshot(
        trackId: '1',
        status: PlaybackStatus.playing,
        position: Duration(seconds: 1),
        duration: Duration(minutes: 4),
      ),
    );

    var fullNotifications = 0;
    var tickNotifications = 0;
    controller.addListener(() => fullNotifications++);
    controller.playbackListenable.addListener(() => tickNotifications++);

    engine.emit(
      const PlaybackSnapshot(
        trackId: '1',
        status: PlaybackStatus.playing,
        position: Duration(seconds: 2),
        duration: Duration(minutes: 4),
      ),
    );

    expect(fullNotifications, 0);
    expect(tickNotifications, 1);
    expect(
      controller.playbackListenable.value.position,
      const Duration(seconds: 2),
    );
  });

  test(
    'playNext, addToQueue, and setCrossfade preserve queue and update DSP',
    () async {
      final controller = PlayerController();
      addTearDown(controller.dispose);

      final extra = const Track(id: 'x1', title: 'Extra', artist: 'Artist');
      controller.playNext(extra);
      expect(controller.queue.tracks[1].id, 'x1');

      final tail = const Track(id: 'x2', title: 'Tail', artist: 'Artist');
      controller.addToQueue(tail);
      expect(controller.queue.tracks.last.id, 'x2');

      await controller.setCrossfade(const Duration(seconds: 5));
      expect(controller.dspProfile.crossfade, const Duration(seconds: 5));
    },
  );

  test(
    'startRadio uses EmbeddingRepository similarity when available',
    () async {
      final tracks = [
        const Track(id: 's1', title: 'Seed', artist: 'A'),
        const Track(id: 'd1', title: 'Far', artist: 'B'),
        const Track(id: 'e1', title: 'Close', artist: 'C'),
      ];
      final controller = PlayerController(
        tracks: tracks,
        libraryTracks: tracks,
        embeddingRepository: _MemoryEmbeddingRepo({
          's1': [1.0, 0.0],
          'd1': [0.0, 1.0],
          'e1': [0.99, 0.14],
        }),
      );
      addTearDown(controller.dispose);

      await controller.startRadio(seed: tracks.first);
      expect(controller.queue.tracks[1].id, 'e1');
    },
  );

  test(
    'searchLibraryAsync combines lexical matches with SemanticSearchScorer',
    () async {
      final tracks = [
        const Track(id: 's1', title: 'Rainy Drive', artist: 'Aurora'),
        const Track(id: 'e1', title: 'Velvet Highway', artist: 'Mira'),
        const Track(id: 'f1', title: 'Sunny March', artist: 'Brass'),
      ];
      final controller = PlayerController(
        tracks: tracks,
        libraryTracks: tracks,
        embeddingRepository: _MemoryEmbeddingRepo({
          's1': [1.0, 0.0],
          'e1': [0.98, 0.19],
          'f1': [0.0, 1.0],
        }),
      );
      addTearDown(controller.dispose);

      final results = await controller.searchLibraryAsync('Rainy Drive');
      expect(results.first.id, 's1');
      expect(results[1].id, 'e1');
    },
  );

  test(
    'refreshAiRecommendations populates aiRecommendations from embeddings',
    () async {
      final tracks = [
        const Track(id: 's1', title: 'Seed', artist: 'Aurora'),
        const Track(id: 'd1', title: 'Far', artist: 'Other'),
        const Track(id: 'e1', title: 'Acoustic Match', artist: 'Nova'),
      ];
      final controller = PlayerController(
        tracks: tracks,
        libraryTracks: tracks,
        embeddingRepository: _MemoryEmbeddingRepo({
          's1': [1.0, 0.0],
          'd1': [0.0, 1.0],
          'e1': [0.99, 0.14],
        }),
      );
      addTearDown(controller.dispose);

      await controller.refreshAiRecommendations();
      expect(controller.aiRecommendations, isNotEmpty);
      expect(controller.aiRecommendations.first.id, 'e1');
    },
  );

  test(
    'sleepTimer, mood filter, device auto-EQ, and playlist co-pilot work',
    () async {
      DspProfile? savedProfile;
      String? savedDevice;
      final loadedProfile = DspProfile.fromPreset(
        EqPreset.vocal,
        crossfade: const Duration(seconds: 6),
      );
      final controller = PlayerController(
        onSaveDeviceDsp: (deviceId, profile) async {
          savedDevice = deviceId;
          savedProfile = profile;
        },
        onLoadDeviceDsp: (deviceId) async =>
            deviceId == 'usb_dac' ? loadedProfile : null,
      );
      addTearDown(controller.dispose);

      controller.setHomeMoodFilter(MoodFilter.focus);
      expect(controller.homeMoodFilter, MoodFilter.focus);

      controller.startSleepTimer(const Duration(minutes: 15));
      expect(controller.sleepTimerRemaining, isNotNull);
      controller.cancelSleepTimer();
      expect(controller.sleepTimerRemaining, isNull);

      await controller.setAudioOutputDevice('usb_dac');
      expect(controller.dspProfile.crossfade, const Duration(seconds: 6));

      await controller.setCrossfade(const Duration(seconds: 3));
      expect(savedDevice, 'usb_dac');
      expect(savedProfile?.crossfade, const Duration(seconds: 3));

      final copilot = await controller.suggestBetterPlaylistTracks(
        PlayerController.demoLibrary.take(2).toList(),
      );
      expect(copilot.suggestions, isNotEmpty);
    },
  );

  group('library filters', () {
    late List<Track> mixedTracks;

    setUp(() {
      mixedTracks = [
        Track(
          id: 't1',
          title: 'Lossless Track',
          artist: 'Artist A',
          sourceId: 'local',
          format: 'FLAC',
          bitrate: 1411,
          trackNumber: 1,
          discNumber: 1,
          album: 'Album A',
        ),
        Track(
          id: 't2',
          title: 'Lossy Track',
          artist: 'Artist A',
          sourceId: 'local',
          format: 'MP3',
          bitrate: 320,
          trackNumber: 2,
          discNumber: 1,
          album: 'Album A',
        ),
        Track(
          id: 't3',
          title: 'Plugin Track',
          artist: 'Artist B',
          sourceId: 'opensubsonic',
          format: 'OPUS',
          bitrate: 160,
          album: null,
        ),
        Track(
          id: 't4',
          title: 'No Number Track',
          artist: 'Artist C',
          sourceId: 'local',
          format: 'FLAC',
          album: 'Album C',
        ),
      ];
    });

    test('source filter retains only matching source tracks', () {
      final controller = PlayerController(libraryTracks: mixedTracks);
      addTearDown(controller.dispose);

      controller.setLibrarySourceFilter('local');
      final filtered = controller.sortedLibraryTracks;
      expect(filtered.length, 3);
      expect(filtered.every((t) => t.sourceId == 'local'), isTrue);

      controller.setLibrarySourceFilter('opensubsonic');
      final filtered2 = controller.sortedLibraryTracks;
      expect(filtered2.length, 1);
      expect(filtered2.single.id, 't3');

      controller.setLibrarySourceFilter(null);
      expect(controller.sortedLibraryTracks.length, 4);
    });

    test('format filter retains only matching format tracks', () {
      final controller = PlayerController(libraryTracks: mixedTracks);
      addTearDown(controller.dispose);

      controller.toggleLibraryFormatFilter('FLAC');
      final filtered = controller.sortedLibraryTracks;
      expect(filtered.length, 2);
      expect(filtered.every((t) => t.format == 'FLAC'), isTrue);

      // Toggle FLAC off -> back to all tracks
      controller.toggleLibraryFormatFilter('FLAC');
      final filtered2 = controller.sortedLibraryTracks;
      expect(filtered2.length, 4);

      // Add MP3 filter -> only MP3 tracks
      controller.toggleLibraryFormatFilter('MP3');
      final filtered3 = controller.sortedLibraryTracks;
      expect(filtered3.length, 1);
      expect(filtered3.single.id, 't2');

      controller.clearLibraryFormatFilters();
      expect(controller.sortedLibraryTracks.length, 4);
      expect(controller.libraryFormatFilters, isEmpty);
    });

    test('lossless only filter retains lossless tracks', () {
      final controller = PlayerController(libraryTracks: mixedTracks);
      addTearDown(controller.dispose);

      controller.setLibraryLosslessOnly(true);
      final filtered = controller.sortedLibraryTracks;
      expect(filtered.length, 2);
      expect(filtered.any((t) => t.id == 't1'), isTrue);
      expect(filtered.any((t) => t.id == 't4'), isTrue);
      expect(filtered.any((t) => t.id == 't2'), isFalse);
      expect(filtered.any((t) => t.id == 't3'), isFalse);

      controller.setLibraryLosslessOnly(false);
      expect(controller.sortedLibraryTracks.length, 4);
    });

    test(
      'album complete only filter retains tracks with track/disc numbers',
      () {
        final controller = PlayerController(libraryTracks: mixedTracks);
        addTearDown(controller.dispose);

        controller.setLibraryAlbumCompleteOnly(true);
        final filtered = controller.sortedLibraryTracks;
        expect(filtered.length, 2);
        expect(filtered.any((t) => t.id == 't1'), isTrue);
        expect(filtered.any((t) => t.id == 't2'), isTrue);
        expect(filtered.any((t) => t.id == 't3'), isFalse);
        expect(filtered.any((t) => t.id == 't4'), isFalse);

        controller.setLibraryAlbumCompleteOnly(false);
        expect(controller.sortedLibraryTracks.length, 4);
      },
    );

    test('all filters combined narrow results correctly', () {
      final controller = PlayerController(libraryTracks: mixedTracks);
      addTearDown(controller.dispose);

      controller.setLibrarySourceFilter('local');
      controller.toggleLibraryFormatFilter('FLAC');
      controller.setLibraryLosslessOnly(true);
      controller.setLibraryAlbumCompleteOnly(true);

      final filtered = controller.sortedLibraryTracks;
      expect(filtered.length, 1);
      expect(filtered.single.id, 't1');
    });

    test('clearLibraryFilters resets all filters', () {
      final controller = PlayerController(libraryTracks: mixedTracks);
      addTearDown(controller.dispose);

      controller.setLibrarySourceFilter('local');
      controller.toggleLibraryFormatFilter('FLAC');
      controller.setLibraryLosslessOnly(true);
      controller.setLibraryAlbumCompleteOnly(true);

      expect(controller.hasLibraryFilters, isTrue);

      controller.clearLibraryFilters();

      expect(controller.hasLibraryFilters, isFalse);
      expect(controller.librarySourceFilter, isNull);
      expect(controller.libraryFormatFilters, isEmpty);
      expect(controller.libraryLosslessOnly, isFalse);
      expect(controller.libraryAlbumCompleteOnly, isFalse);
      expect(controller.sortedLibraryTracks.length, 4);
    });
  });

  group('lyrics providers', () {
    test('default providers are ordered by priority', () {
      final controller = PlayerController();
      addTearDown(controller.dispose);

      final providers = controller.lyricsProviders;
      expect(providers.length, 4);
      expect(providers[0].name, 'Cache');
      expect(providers[0].priority, 0);
      expect(providers[1].name, 'Embedded Tags');
      expect(providers[1].priority, 1);
      expect(providers[2].name, 'Sidecar Files');
      expect(providers[2].priority, 2);
      expect(providers[3].name, 'LRCLIB');
      expect(providers[3].priority, 3);
      expect(providers.every((p) => p.enabled), isTrue);
    });

    test('setLyricsProviderPriority reorders providers', () {
      final controller = PlayerController();
      addTearDown(controller.dispose);

      controller.setLyricsProviderPriority('LRCLIB', 0);
      final providers = controller.lyricsProviders;
      expect(providers[0].name, 'LRCLIB');
      expect(providers[0].priority, 0);
      expect(providers[1].name, 'Cache');
      expect(providers[1].priority, 1);
      expect(providers[2].name, 'Embedded Tags');
      expect(providers[2].priority, 2);
      expect(providers[3].name, 'Sidecar Files');
      expect(providers[3].priority, 3);
    });

    test('toggleLyricsProviderEnabled flips enabled state', () {
      final controller = PlayerController();
      addTearDown(controller.dispose);

      expect(
        controller.lyricsProviders
            .firstWhere((p) => p.name == 'LRCLIB')
            .enabled,
        isTrue,
      );

      controller.toggleLyricsProviderEnabled('LRCLIB');
      expect(
        controller.lyricsProviders
            .firstWhere((p) => p.name == 'LRCLIB')
            .enabled,
        isFalse,
      );

      controller.toggleLyricsProviderEnabled('LRCLIB');
      expect(
        controller.lyricsProviders
            .firstWhere((p) => p.name == 'LRCLIB')
            .enabled,
        isTrue,
      );
    });

    test('reorderLyricsProviders moves provider to new index', () {
      final controller = PlayerController();
      addTearDown(controller.dispose);

      controller.reorderLyricsProviders(3, 0);
      final providers = controller.lyricsProviders;
      expect(providers[0].name, 'LRCLIB');
      expect(providers[0].priority, 0);
      expect(providers[1].name, 'Cache');
      expect(providers[1].priority, 1);
      expect(providers[2].name, 'Embedded Tags');
      expect(providers[2].priority, 2);
      expect(providers[3].name, 'Sidecar Files');
      expect(providers[3].priority, 3);
    });

    test('setLyricsProviderPriority with unknown name is no-op', () {
      final controller = PlayerController();
      addTearDown(controller.dispose);

      controller.setLyricsProviderPriority('Unknown', 0);
      expect(controller.lyricsProviders.length, 4);
      expect(controller.lyricsProviders[0].name, 'Cache');
    });

    test('toggleLyricsProviderEnabled with unknown name is no-op', () {
      final controller = PlayerController();
      addTearDown(controller.dispose);

      controller.toggleLyricsProviderEnabled('Unknown');
      expect(controller.lyricsProviders.length, 4);
      expect(controller.lyricsProviders.every((p) => p.enabled), isTrue);
    });
  });

  group('EQ profiles', () {
    test(
      'saveEqProfile stores a named snapshot of the current DSP profile',
      () async {
        final controller = PlayerController();
        addTearDown(controller.dispose);

        await controller.setEqBandGain(0, 5.0);

        await controller.saveEqProfile('My Rock Profile');
        expect(controller.eqProfiles.length, 1);
        final entry = controller.eqProfiles.single;
        expect(entry.name, 'My Rock Profile');
        expect(entry.profile.eqBands[0].gainDb, 5.0);
      },
    );

    test('saveEqProfile with blank name is a no-op', () async {
      final controller = PlayerController();
      addTearDown(controller.dispose);

      await controller.saveEqProfile('');
      await controller.saveEqProfile('   ');
      expect(controller.eqProfiles.isEmpty, isTrue);
    });

    test(
      'loadEqProfile applies a saved profile as the active DSP profile',
      () async {
        final controller = PlayerController();
        addTearDown(controller.dispose);

        await controller.saveEqProfile('Bassy');
        await controller.setEqBandGain(0, 9.0);
        await controller.saveEqProfile('Treble');

        await controller.loadEqProfile(controller.eqProfiles.first.id);
        expect(controller.selectedPreset, isNull);
        expect(controller.dspProfile.eqBands[0].gainDb, 9.0);
      },
    );

    test('loadEqProfile with unknown id is a no-op', () async {
      final controller = PlayerController();
      addTearDown(controller.dispose);

      await controller.saveEqProfile('Only');
      await controller.loadEqProfile('nonexistent_id');
      expect(controller.eqProfiles.length, 1);
    });

    test('deleteEqProfile removes a saved profile', () async {
      final controller = PlayerController();
      addTearDown(controller.dispose);

      await controller.saveEqProfile('A');
      await controller.saveEqProfile('B');
      expect(controller.eqProfiles.length, 2);

      // eqProfiles sorts descending by name, so last is 'A'.
      await controller.deleteEqProfile(controller.eqProfiles.last.id);
      expect(controller.eqProfiles.length, 1);
      expect(controller.eqProfiles.single.name, 'B');
    });

    test('renameEqProfile changes a saved profile name', () async {
      final controller = PlayerController();
      addTearDown(controller.dispose);

      await controller.saveEqProfile('Old Name');
      final id = controller.eqProfiles.single.id;

      await controller.renameEqProfile(id, 'New Name');
      expect(controller.eqProfiles.single.name, 'New Name');
    });

    test('renameEqProfile with blank name or unknown id is a no-op', () async {
      final controller = PlayerController();
      addTearDown(controller.dispose);

      await controller.saveEqProfile('Only');
      final id = controller.eqProfiles.single.id;

      await controller.renameEqProfile(id, '');
      await controller.renameEqProfile('unknown', 'X');
      expect(controller.eqProfiles.single.name, 'Only');
    });
  });

  group('Sidebar layout', () {
    test('sidebarLayoutConfig defaults to 4 visible items in order', () {
      final controller = PlayerController();
      addTearDown(controller.dispose);

      final config = controller.sidebarLayoutConfig;
      final visible = config.visibleSidebarSections;
      expect(visible.length, 4);
      expect(visible.map((s) => s.id), [
        'home',
        'library',
        'search',
        'settings',
      ]);
    });

    test('setSidebarSectionVisible toggles visibility and persists', () async {
      final controller = PlayerController();
      addTearDown(controller.dispose);

      await controller.setSidebarSectionVisible('search', false);
      expect(
        controller.sidebarLayoutConfig.sidebarSections['search']?.visible,
        isFalse,
      );
      expect(controller.sidebarLayoutConfig.visibleSidebarSections.length, 3);

      await controller.setSidebarSectionVisible('search', true);
      expect(
        controller.sidebarLayoutConfig.sidebarSections['search']?.visible,
        isTrue,
      );
      expect(controller.sidebarLayoutConfig.visibleSidebarSections.length, 4);
    });

    test('setSidebarSectionOrder reorders visible sidebar items', () async {
      final controller = PlayerController();
      addTearDown(controller.dispose);

      await controller.setSidebarSectionOrder([
        'settings',
        'home',
        'library',
        'search',
      ]);
      final ordered = controller.sidebarLayoutConfig.visibleSidebarSections;
      expect(ordered.map((s) => s.id), [
        'settings',
        'home',
        'library',
        'search',
      ]);
      expect(ordered.map((s) => s.order), [0, 1, 2, 3]);
    });

    test('setSidebarSectionOrder with unknown id is a no-op', () async {
      final controller = PlayerController();
      addTearDown(controller.dispose);

      await controller.setSidebarSectionOrder([
        'settings',
        'home',
        'library',
        'nope',
      ]);
      final ordered = controller.sidebarLayoutConfig.visibleSidebarSections;
      expect(ordered.map((s) => s.id), [
        'home',
        'library',
        'search',
        'settings',
      ]);
    });
  });
}

final class _MemoryEmbeddingRepo implements EmbeddingRepository {
  _MemoryEmbeddingRepo(this._vectors);

  final Map<String, List<double>> _vectors;

  @override
  Future<Map<String, List<double>>> allEmbeddings() async => _vectors;

  @override
  Future<TrackEmbedding?> getEmbedding(String trackId) async => null;

  @override
  Future<void> upsertEmbedding(TrackEmbedding embedding) async {}
}
