import 'dart:async';

import 'package:core_domain/core_domain.dart';
import 'package:test/test.dart';

Track track(String id) => Track(
  id: id,
  title: 'Title $id',
  artist: 'Artist',
  uri: Uri.file('/music/$id.flac'),
);

void main() {
  late FakeAudioEngine engine;
  late FakeQueueRepository repository;
  late QueueController queue;
  late PlaybackCoordinator coordinator;

  setUp(() {
    engine = FakeAudioEngine();
    repository = FakeQueueRepository();
    queue = QueueController();
    coordinator = PlaybackCoordinator(
      engine: engine,
      queueRepository: repository,
      queue: queue,
      persistInterval: const Duration(milliseconds: 20),
    );
  });

  tearDown(() async {
    await coordinator.dispose();
  });

  test(
    'restore writes the persisted order, index, position, and modes',
    () async {
      final tracks = [track('a'), track('b'), track('c')];
      repository.checkpoint = PersistedQueue(
        tracks: tracks,
        activeIndex: 1,
        position: const Duration(seconds: 33),
        shuffleEnabled: true,
        repeatMode: RepeatMode.all,
      );

      final restored = await coordinator.restore();

      expect(restored, isTrue);
      expect(coordinator.queue.snapshot.tracks, tracks);
      expect(coordinator.queue.snapshot.currentIndex, 1);
      expect(coordinator.queue.snapshot.shuffleEnabled, isTrue);
      expect(coordinator.queue.snapshot.repeatMode, RepeatMode.all);
      expect(engine.loadedItems.map((i) => i.trackId), ['a', 'b', 'c']);
      expect(engine.loadedIndex, 1);
      expect(engine.loadedStartAt, const Duration(seconds: 33));
      expect(engine.played, 0, reason: 'cold boot restores paused');
    },
  );

  test('restore returns false when no checkpoint exists', () async {
    expect(await coordinator.restore(), isFalse);
    expect(engine.loadedItems, isEmpty);
  });

  test('playAt loads the full queue at the selected index and plays', () async {
    queue.restore([track('a'), track('b'), track('c')]);

    await coordinator.playAt(2);

    expect(engine.loadedItems.map((i) => i.trackId), ['a', 'b', 'c']);
    expect(engine.loadedIndex, 2);
    expect(engine.loadedStartAt, Duration.zero);
    expect(engine.played, 1);
    expect(queue.snapshot.currentIndex, 2);
  });

  test('next and previous load and play the adjacent queue entry', () async {
    queue.restore([track('a'), track('b'), track('c')], startIndex: 1);

    await coordinator.next();
    expect(engine.loadedIndex, 2);
    expect(engine.played, 1);

    await coordinator.previous();
    expect(engine.loadedIndex, 1);
    expect(engine.played, 2);
  });

  test('auto-advances on completed using queue advance rules', () async {
    queue.restore([track('a'), track('b'), track('c')], startIndex: 0);

    engine.emit(
      const PlaybackSnapshot(
        trackId: 'a',
        status: PlaybackStatus.playing,
        position: Duration(seconds: 10),
        duration: Duration(seconds: 30),
      ),
    );
    engine.emit(
      const PlaybackSnapshot(
        trackId: 'a',
        status: PlaybackStatus.completed,
        position: Duration(seconds: 30),
        duration: Duration(seconds: 30),
      ),
    );
    await Future<void>.delayed(Duration.zero);
    await Future<void>.delayed(Duration.zero);

    expect(queue.snapshot.currentIndex, 1);
    expect(engine.loadedIndex, 1);
    expect(engine.played, greaterThanOrEqualTo(1));
  });

  test(
    'engine track changes move the queue cursor without reloading',
    () async {
      queue.restore([track('a'), track('b'), track('c')]);

      engine.emit(
        const PlaybackSnapshot(
          trackId: 'b',
          status: PlaybackStatus.playing,
          position: Duration(seconds: 5),
        ),
      );

      expect(queue.snapshot.currentIndex, 1);
      expect(engine.loadedItems, isEmpty);
    },
  );

  test('pausing flushes the checkpoint immediately', () async {
    queue.restore([track('a'), track('b')], startIndex: 1);

    engine.emit(
      const PlaybackSnapshot(
        trackId: 'b',
        status: PlaybackStatus.paused,
        position: Duration(seconds: 12),
      ),
    );
    await Future<void>.delayed(Duration.zero);

    expect(repository.writes, isNotEmpty);
    final checkpoint = repository.writes.last;
    expect(checkpoint.tracks, [track('a'), track('b')]);
    expect(checkpoint.activeIndex, 1);
    expect(checkpoint.position, const Duration(seconds: 12));
  });

  test('queue mutations persist immediately without periodic timer', () async {
    queue.setQueue([track('a')]);
    await Future<void>.delayed(Duration.zero);

    expect(repository.writes, hasLength(1));
    expect(repository.writes.last.tracks, [track('a')]);
  });

  test('C6: long playback produces no periodic writes beyond event writes', () async {
    queue.restore([track('a'), track('b')]);
    await coordinator.playAt(0);
    engine.emit(
      const PlaybackSnapshot(
        trackId: 'a',
        status: PlaybackStatus.playing,
        position: Duration.zero,
        duration: Duration(minutes: 12),
      ),
    );
    await Future<void>.delayed(Duration.zero);
    repository.writes.clear();

    // Simulate 10 minutes (600s) of playback position ticks without pause/seek/track change.
    for (var sec = 1; sec <= 600; sec++) {
      engine.emit(
        PlaybackSnapshot(
          trackId: 'a',
          status: PlaybackStatus.playing,
          position: Duration(seconds: sec),
          duration: const Duration(minutes: 12),
        ),
      );
    }
    await Future<void>.delayed(const Duration(milliseconds: 60));
    expect(repository.writes, isEmpty);

    // Track change flushes checkpoint immediately; new coordinator restores it.
    engine.emit(
      const PlaybackSnapshot(
        trackId: 'b',
        status: PlaybackStatus.playing,
        position: Duration.zero,
        duration: Duration(minutes: 4),
      ),
    );
    await Future<void>.delayed(Duration.zero);
    expect(repository.writes, isNotEmpty);
    expect(repository.writes.last.activeIndex, 1);

    final restoredCoordinator = PlaybackCoordinator(
      engine: FakeAudioEngine(),
      queueRepository: repository,
      queue: QueueController(),
    );
    final restored = await restoredCoordinator.restore();
    expect(restored, isTrue);
    expect(restoredCoordinator.queue.snapshot.currentIndex, 1);
    await restoredCoordinator.dispose();
  });

  test('flushing an empty queue clears the old checkpoint', () async {
    queue.restore([track('a')]);
    await coordinator.flush();
    repository.writes.clear();

    queue.restore([]);
    await coordinator.flush();

    expect(repository.cleared, isTrue);
    expect(repository.writes, isEmpty);
  });

  test('tracks without a resolvable uri cannot be loaded', () async {
    queue.restore([
      const Track(id: 'broken', title: 'Broken', artist: 'Nobody'),
    ]);

    await expectLater(coordinator.playAt(0), throwsA(isA<StateError>()));
  });

  test(
    'self-heals zero duration from engine snapshot without skipping',
    () async {
      final library = FakeLibraryRepository();
      final c = PlaybackCoordinator(
        engine: engine,
        queueRepository: repository,
        libraryRepository: library,
        queue: QueueController(),
        persistInterval: const Duration(milliseconds: 20),
      );
      c.queue.restore([
        Track(
          id: 'vbr',
          title: 'VBR',
          artist: 'A',
          uri: Uri.file('/music/vbr.mp3'),
          duration: Duration.zero,
        ),
      ]);

      // Engine reports real duration after probing (track was "0:00" in DB).
      engine.emit(
        const PlaybackSnapshot(
          trackId: 'vbr',
          status: PlaybackStatus.playing,
          position: Duration(seconds: 1),
          duration: Duration(minutes: 3, seconds: 44),
        ),
      );
      await Future<void>.delayed(Duration.zero);

      expect(
        c.queue.snapshot.currentTrack?.duration,
        const Duration(minutes: 3, seconds: 44),
      );
      expect(
        library.updatedDurations['vbr'],
        const Duration(minutes: 3, seconds: 44),
      );
      expect(c.skipGuardTripped, isFalse);
      await c.dispose();
    },
  );

  group('source-agnostic queue + EQ pipeline (local + remote)', () {
    test('local and remote tracks load with correct isRemote flags', () async {
      final local = Track(
        id: 'local-1',
        title: 'Night Drive',
        artist: 'Aurora',
        uri: Uri.file('/music/night_drive.flac'),
      );
      final remote = Track(
        id: 'sub-1',
        title: 'Neon',
        artist: 'Aurora',
        sourceId: 'opensubsonic',
        uri: Uri.parse('https://navidrome.local/rest/stream.view?id=s1'),
      );
      queue.restore([local, remote]);

      await coordinator.playAt(0);

      expect(engine.loadedItems.map((i) => i.trackId), ['local-1', 'sub-1']);
      expect(engine.loadedItems.map((i) => i.isRemote), [false, true]);
      expect(engine.loadedIndex, 0);
      expect(engine.played, 1);

      // Advance onto the remote track: same queue, source flag flips to true.
      await coordinator.next();
      expect(queue.snapshot.currentTrack, remote);
      expect(engine.loadedItems.last.isRemote, isTrue);
    });

    test('same EQ profile applied regardless of source', () async {
      final local = Track(
        id: 'local-1',
        title: 'Night Drive',
        artist: 'Aurora',
        uri: Uri.file('/music/night_drive.flac'),
      );
      final remote = Track(
        id: 'sub-1',
        title: 'Neon',
        artist: 'Aurora',
        sourceId: 'opensubsonic',
        uri: Uri.parse('https://navidrome.local/rest/stream.view?id=s1'),
      );
      final profile = DspProfile.fromPreset(EqPreset.bassBoost);

      queue.restore([local, remote]);

      // Local track playing: apply the 10-band EQ.
      await coordinator.playAt(0);
      await coordinator.setDspProfile(profile);
      expect(engine.appliedProfiles, [profile]);
      expect(engine.appliedProfiles.last.eqBands, hasLength(10));

      // Switch to the remote stream: EQ persists across the source boundary.
      await coordinator.next();
      await coordinator.setDspProfile(profile);
      expect(engine.appliedProfiles, [profile, profile]);
      expect(
        engine.appliedProfiles.every((p) => p.eqBands.length == 10),
        isTrue,
      );
    });

    test(
      'stream source item carries remote flag and a resolvable URI',
      () async {
        final remote = Track(
          id: 'sub-1',
          title: 'Neon',
          artist: 'Aurora',
          sourceId: 'opensubsonic',
          uri: Uri.parse('https://navidrome.local/rest/stream.view?id=s1'),
        );
        queue.restore([remote]);

        await coordinator.playAt(0);

        final item = engine.loadedItems.single;
        expect(item.trackId, 'sub-1');
        expect(item.isRemote, isTrue);
        expect(item.uri.scheme, 'https');
        expect(item.uri.host, 'navidrome.local');
      },
    );
  });

  group('lyrics', () {
    late FakeLyricsRepository lyricsRepo;

    setUp(() {
      lyricsRepo = FakeLyricsRepository();
    });

    test('emits cached lyrics when the track changes', () async {
      final payload = LyricsPayload(
        lines: const [LyricLine(start: Duration.zero, text: 'Hello')],
        source: 'cache',
      );
      lyricsRepo.cache[track('a').id] = payload;

      final coordinator = PlaybackCoordinator(
        engine: engine,
        queueRepository: repository,
        lyricsRepository: lyricsRepo,
        queue: queue,
      );

      queue.setQueue([track('a')]);
      final heard = <LyricsPayload?>[];
      final sub = coordinator.lyrics.listen(heard.add);
      engine.emit(
        const PlaybackSnapshot(trackId: 'a', status: PlaybackStatus.playing),
      );
      await Future<void>.delayed(Duration.zero);

      expect(heard.last, payload);
      await sub.cancel();
      await coordinator.dispose();
    });

    test('fetches online when cache misses and writes to the repo', () async {
      final fetched = LyricsPayload(
        lines: const [LyricLine(start: Duration.zero, text: 'Fetched')],
        source: 'lrclib',
      );
      var fetchCalls = 0;
      final coordinator = PlaybackCoordinator(
        engine: engine,
        queueRepository: repository,
        lyricsRepository: lyricsRepo,
        lyricsFetcher: (track) async {
          fetchCalls++;
          return fetched;
        },
        queue: queue,
      );

      queue.restore([track('a')]);
      engine.emit(
        const PlaybackSnapshot(trackId: 'a', status: PlaybackStatus.playing),
      );
      await Future<void>.delayed(Duration.zero);

      expect(fetchCalls, 1);
      expect(identical(coordinator.currentLyrics, fetched), isTrue);
      expect(lyricsRepo.written, isNotEmpty);
      expect(lyricsRepo.written.last.$1.id, 'a');
      expect(lyricsRepo.written.last.$2.source, 'lrclib');
    });

    test('refreshLyrics refetches from the online source', () async {
      final first = LyricsPayload(
        lines: const [LyricLine(start: Duration.zero, text: 'First')],
        source: 'lrclib',
      );
      final second = LyricsPayload(
        lines: const [LyricLine(start: Duration.zero, text: 'Second')],
        source: 'lrclib',
      );
      var fetchCalls = 0;
      final coordinator = PlaybackCoordinator(
        engine: engine,
        queueRepository: repository,
        lyricsRepository: lyricsRepo,
        lyricsFetcher: (track) async {
          fetchCalls++;
          return fetchCalls == 1 ? first : second;
        },
        queue: queue,
      );

      queue.restore([track('a')]);
      engine.emit(
        const PlaybackSnapshot(trackId: 'a', status: PlaybackStatus.playing),
      );
      await Future<void>.delayed(Duration.zero);
      expect(fetchCalls, 1);
      expect(coordinator.currentLyrics, first);

      await coordinator.refreshLyrics();
      expect(fetchCalls, 2);
      expect(coordinator.currentLyrics, second);
    });

    test('emits null when there is no cache and no fetcher', () async {
      final coordinator = PlaybackCoordinator(
        engine: engine,
        queueRepository: repository,
        queue: queue,
      );

      queue.restore([track('a')]);
      engine.emit(
        const PlaybackSnapshot(trackId: 'a', status: PlaybackStatus.playing),
      );
      await Future<void>.delayed(Duration.zero);

      expect(coordinator.currentLyrics, isNull);
      await coordinator.dispose();
    });

    test('forwards Track.streamHeaders to AudioSourceItem.headers', () async {
      final engine = FakeAudioEngine();
      final queue = QueueController();
      final coordinator = PlaybackCoordinator(
        engine: engine,
        queueRepository: FakeQueueRepository(),
        queue: queue,
      );
      final remoteTrack = Track(
        id: 'r1',
        title: 'Streamed',
        artist: 'Artist',
        sourceId: 'community.jiosaavn',
        uri: Uri.parse('https://aac.saavncdn.com/track.aac'),
        streamHeaders: const {
          'User-Agent': 'MusicPlayer/1.0',
          'Referer': 'https://www.jiosaavn.com',
        },
      );
      queue.restore([remoteTrack]);
      await coordinator.playAt(0);
      expect(
        engine.loadedItems.single.headers['User-Agent'],
        'MusicPlayer/1.0',
      );
      expect(
        engine.loadedItems.single.headers['Referer'],
        'https://www.jiosaavn.com',
      );
      await coordinator.dispose();
    });

    test(
      'recovers expired/403 remote stream at last position via trackRefresher',
      () async {
        final engine = FakeAudioEngine();
        final queue = QueueController();
        final coordinator = PlaybackCoordinator(
          engine: engine,
          queueRepository: FakeQueueRepository(),
          queue: queue,
          trackRefresher: (failed) async => Track(
            id: failed.id,
            title: failed.title,
            artist: failed.artist,
            sourceId: 'backup.audio',
            uri: Uri.parse('https://backup.cdn.test/fresh.opus'),
            streamHeaders: const {'Authorization': 'Bearer fresh'},
          ),
        );
        final remoteTrack = Track(
          id: 'r2',
          title: 'Expiring Stream',
          artist: 'Artist',
          sourceId: 'primary.audio',
          uri: Uri.parse('https://primary.cdn.test/expired.opus'),
        );
        queue.restore([remoteTrack]);
        await coordinator.playAt(0);
        final playedBeforeError = engine.played;

        engine.emit(
          const PlaybackSnapshot(
            trackId: 'r2',
            status: PlaybackStatus.error,
            position: Duration(seconds: 42),
            error: 'HTTP 403 Forbidden',
          ),
        );
        await Future<void>.delayed(Duration.zero);

        expect(
          engine.loadedItems.single.uri,
          Uri.parse('https://backup.cdn.test/fresh.opus'),
        );
        expect(
          engine.loadedItems.single.headers['Authorization'],
          'Bearer fresh',
        );
        expect(engine.loadedStartAt, const Duration(seconds: 42));
        expect(engine.played, playedBeforeError + 1);
        await coordinator.dispose();
      },
    );

    test('playAt and next resolve uncached online tracks (uri == null) via trackRefresher', () async {
      final engine = FakeAudioEngine();
      final queue = QueueController();
      final coordinator = PlaybackCoordinator(
        engine: engine,
        queueRepository: FakeQueueRepository(),
        queue: queue,
        trackRefresher: (unresolved) async => Track(
          id: unresolved.id,
          title: unresolved.title,
          artist: unresolved.artist,
          sourceId: unresolved.sourceId,
          uri: Uri.parse('https://stream.example.com/${unresolved.id}.opus'),
        ),
      );
      final localTrack = Track(
        id: 'local-1',
        title: 'Local Intro',
        artist: 'Artist',
        uri: Uri.parse('file:///music/intro.flac'),
      );
      final unresolvedOnline = Track(
        id: 'xjxP6t2GhWI',
        title: 'Remote Song',
        artist: 'YT Artist',
        sourceId: 'ytmusic',
      );
      queue.setQueue([localTrack, unresolvedOnline], startIndex: 0);

      await coordinator.playAt(0);
      expect(engine.loadedItems.first.trackId, 'local-1');

      await coordinator.next();
      expect(queue.snapshot.currentIndex, 1);
      expect(
        queue.snapshot.tracks[1].uri,
        Uri.parse('https://stream.example.com/xjxP6t2GhWI.opus'),
      );
      expect(engine.loadedItems.last.trackId, 'xjxP6t2GhWI');
      await coordinator.dispose();
    });

    test('playAt handles trackRefresher exception gracefully, logs warning, and skips to next playable track', () async {
      final engine = FakeAudioEngine();
      final queue = QueueController();
      final warnings = <String>[];
      final coordinator = PlaybackCoordinator(
        engine: engine,
        queueRepository: FakeQueueRepository(),
        queue: queue,
        onRecoveryWarning: warnings.add,
        trackRefresher: (unresolved) async {
          if (unresolved.id == 'broken-remote') {
            throw Exception('Smart Replace could not resolve "Dai Dai"');
          }
          return unresolved;
        },
      );
      final broken = Track(
        id: 'broken-remote',
        title: 'Dai Dai',
        artist: 'Shakira & Burna Boy',
        sourceId: 'ytmusic',
      );
      final fallbackLocal = Track(
        id: 'local-ok',
        title: 'Fallback Song',
        artist: 'Local Artist',
        uri: Uri.parse('file:///music/fallback.flac'),
      );
      queue.setQueue([broken, fallbackLocal], startIndex: 0);

      await coordinator.playAt(0);

      expect(warnings, isNotEmpty);
      expect(warnings.first, contains('Dai Dai'));
      expect(engine.loadedItems.last.trackId, 'local-ok');
      await coordinator.dispose();
    });

    test('playAt stops previously playing track and throws when single remote track fails to resolve', () async {
      final engine = FakeAudioEngine();
      final queue = QueueController();
      final coordinator = PlaybackCoordinator(
        engine: engine,
        queueRepository: FakeQueueRepository(),
        queue: queue,
        trackRefresher: (_) async =>
            throw Exception('Smart Replace could not resolve "Radhimaa"'),
      );
      final localTrack = Track(
        id: 'local-playing',
        title: 'Local Song',
        artist: 'Local Artist',
        uri: Uri.parse('file:///music/local.flac'),
      );
      queue.setQueue([localTrack], startIndex: 0);
      await coordinator.playAt(0);
      expect(engine.played, 1);

      const brokenRemote = Track(
        id: 'broken-only',
        title: 'Radhimaa',
        artist: 'Sai Abhyankkar',
        sourceId: 'ytmusic',
      );
      queue.setQueue([brokenRemote], startIndex: 0);
      await expectLater(coordinator.playAt(0), throwsA(isA<Object>()));
      expect(engine.stopped, 1);
      await coordinator.dispose();
    });

    group('sleep timer', () {
      test('startSleepTimer creates a timed plan with remaining time', () {
        coordinator.startSleepTimer(const Duration(minutes: 15));

        expect(coordinator.sleepTimerPlan, isNotNull);
        expect(coordinator.sleepTimerPlan!.isEndOfTrack, isFalse);
        expect(coordinator.sleepTimerRemaining, isNotNull);
        // Allow a small clock skew between plan creation and the check.
        expect(
          coordinator.sleepTimerRemaining!,
          greaterThanOrEqualTo(const Duration(minutes: 14)),
        );
      });

      test('cancelSleepTimer clears the plan', () {
        coordinator.startSleepTimer(const Duration(minutes: 15));
        coordinator.cancelSleepTimer();

        expect(coordinator.sleepTimerPlan, isNull);
        expect(coordinator.sleepTimerRemaining, isNull);
        expect(coordinator.isSleepTimerEndOfTrack, isFalse);
      });

      test('startEndOfTrackSleepTimer creates an end-of-track plan', () {
        coordinator.startEndOfTrackSleepTimer();

        expect(coordinator.sleepTimerPlan, isNotNull);
        expect(coordinator.sleepTimerPlan!.isEndOfTrack, isTrue);
        expect(coordinator.sleepTimerRemaining, isNull);
        expect(coordinator.isSleepTimerEndOfTrack, isTrue);
      });

      test('volumeFactor tapers through the fade window', () {
        coordinator.startSleepTimer(
          const Duration(minutes: 5),
          fadeWindow: const Duration(seconds: 15),
        );

        // Just after starting, no fade yet.
        expect(
          coordinator.sleepTimerVolumeFactor(DateTime.now()),
          closeTo(1.0, 0.01),
        );
      });

      test('pauses engine on completed status when end-of-track sleep timer is armed', () async {
        coordinator.startEndOfTrackSleepTimer();

        engine.emit(
          const PlaybackSnapshot(
            trackId: 'track-1',
            status: PlaybackStatus.completed,
            position: Duration(seconds: 120),
          ),
        );
        await Future<void>.delayed(Duration.zero);

        expect(engine.paused, 1);
        expect(coordinator.sleepTimerPlan, isNull);
      });

      test(
        'does not pause on completed when no sleep timer is armed',
        () async {
          engine.emit(
            const PlaybackSnapshot(
              trackId: 'track-1',
              status: PlaybackStatus.completed,
              position: Duration(seconds: 120),
            ),
          );
          await Future<void>.delayed(Duration.zero);

          expect(engine.paused, 0);
        },
      );

      test(
        'startSleepTimer while playing pauses engine when timer elapses',
        () async {
          // Use a very short duration so it elapses on the first timer tick.
          coordinator.startSleepTimer(const Duration(milliseconds: 50));

          // Wait for the 1-second periodic timer to tick and detect elapsed.
          await Future<void>.delayed(const Duration(seconds: 2));

          expect(engine.paused, 1);
          expect(coordinator.sleepTimerPlan, isNull);
        },
      );
    });

    test(
      'restore skips persisted tracks with null URI instead of throwing',
      () async {
        repository.checkpoint = PersistedQueue(
          tracks: [
            const Track(
              id: 'zzlQKvx',
              title: 'Expired Remote',
              artist: 'Remote',
            ),
            Track(
              id: 'local-1',
              title: 'Local Track',
              artist: 'Local',
              uri: Uri.parse('file:///music/local.flac'),
            ),
          ],
          activeIndex: 1,
          position: const Duration(seconds: 12),
        );

        final ok = await coordinator.restore();
        expect(ok, isTrue);
        expect(coordinator.queue.snapshot.tracks.map((t) => t.id), ['local-1']);
        expect(coordinator.queue.snapshot.currentIndex, 0);
      },
    );
  });

  test(
    'pre-resolves next online track within 18s of current track completion',
    () async {
      final refreshedIds = <String>[];
      final preCoordinator = PlaybackCoordinator(
        engine: engine,
        queueRepository: repository,
        queue: QueueController(),
        persistInterval: const Duration(milliseconds: 20),
        trackRefresher: (t) async {
          refreshedIds.add(t.id);
          return t.copyWith(
            uri: Uri.parse('https://stream.example.com/${t.id}.m4a'),
          );
        },
      );
      addTearDown(preCoordinator.dispose);

      const first = Track(
        id: 'local_1',
        title: 'First',
        artist: 'Artist',
        duration: Duration(seconds: 30),
      );
      final localFirst = first.copyWith(uri: Uri.file('/music/first.flac'));
      const nextOnline = Track(
        id: 'yt_next',
        sourceId: 'ytmusic',
        title: 'Next Online',
        artist: 'Online Artist',
        duration: Duration(minutes: 3),
      );

      preCoordinator.queue.setQueue([localFirst, nextOnline], startIndex: 0);
      await preCoordinator.playAt(0);
      expect(refreshedIds, isEmpty);

      engine.emit(
        const PlaybackSnapshot(
          trackId: 'local_1',
          status: PlaybackStatus.playing,
          position: Duration(seconds: 15),
          duration: Duration(seconds: 30),
        ),
      );
      await Future<void>.delayed(const Duration(milliseconds: 25));

      expect(refreshedIds, ['yt_next']);
      expect(
        preCoordinator.queue.snapshot.tracks[1].uri,
        Uri.parse('https://stream.example.com/yt_next.m4a'),
      );
    },
  );
}

final class FakeLyricsRepository implements LyricsRepository {
  final Map<String, LyricsPayload> cache = {};
  final List<(Track, LyricsPayload)> written = [];

  @override
  Future<LyricsPayload?> read(Track track) async => cache[track.id];

  @override
  Future<void> write(Track track, LyricsPayload lyrics) async {
    cache[track.id] = lyrics;
    written.add((track, lyrics));
  }

  @override
  Future<void> writeMiss(Track track, {required DateTime at}) async {}
}

final class FakeAudioEngine implements AudioEngine {
  final _state = StreamController<PlaybackSnapshot>.broadcast(sync: true);
  PlaybackSnapshot _current = const PlaybackSnapshot.idle();

  List<AudioSourceItem> loadedItems = const [];
  int loadedIndex = 0;
  Duration loadedStartAt = Duration.zero;
  int played = 0;
  int paused = 0;
  int stopped = 0;
  int nexted = 0;
  int previoused = 0;
  Duration? sought;
  bool disposed = false;

  /// Every [DspProfile] handed to [setDspChain], in order — used to prove the
  /// same EQ chain is applied regardless of whether the source is a local file
  /// or a remote stream.
  final List<DspProfile> appliedProfiles = <DspProfile>[];

  @override
  Stream<PlaybackSnapshot> get stateStream => _state.stream;

  @override
  PlaybackSnapshot get currentState => _current;

  void emit(PlaybackSnapshot snapshot) {
    _current = snapshot;
    _state.add(snapshot);
  }

  @override
  Future<void> loadQueue(
    List<AudioSourceItem> items, {
    int initialIndex = 0,
    Duration startAt = Duration.zero,
  }) async {
    loadedItems = items;
    loadedIndex = initialIndex;
    loadedStartAt = startAt;
    _current = PlaybackSnapshot(
      trackId: items.isEmpty ? null : items[initialIndex].trackId,
      status: PlaybackStatus.loading,
      position: startAt,
    );
  }

  @override
  Future<void> play() async {
    played++;
  }

  @override
  Future<void> pause() async {
    paused++;
  }

  @override
  Future<void> stop() async {
    stopped++;
  }

  @override
  Future<void> skipToNext({
    bool automatic = true,
    RepeatMode repeatMode = RepeatMode.off,
  }) async {
    nexted++;
  }

  @override
  Future<void> skipToPrevious() async {
    previoused++;
  }

  @override
  Future<void> seek(Duration position) async {
    sought = position;
  }

  @override
  Future<void> setDspChain(DspProfile profile) async {
    appliedProfiles.add(profile);
  }

  @override
  Future<void> setAudioOutputDevice(String? deviceId) async {}

  @override
  Future<void> setVolume(double volume) async {}

  @override
  Future<void> prepareNextSource(AudioSourceItem item) async {}

  @override
  Future<void> dispose() async {
    disposed = true;
    await _state.close();
  }
}

final class FakeLibraryRepository implements LibraryRepository {
  final Map<String, Duration> updatedDurations = <String, Duration>{};

  @override
  Future<List<Track>> allTracks() async => const [];

  @override
  Future<void> removeTrack(String trackId) async {}

  @override
  Future<List<Track>> search(String query, {int limit = 50}) async => const [];

  @override
  Future<void> updateTrackDuration(String trackId, Duration duration) async {
    updatedDurations[trackId] = duration;
  }

  @override
  Future<void> updateTrackPalette(
    String trackId,
    int dominantColor, {
    int? secondaryColor,
  }) async {}

  @override
  Future<void> upsertTracks(Iterable<Track> tracks) async {}
}

final class FakeQueueRepository implements QueueRepository {
  PersistedQueue? checkpoint;
  final List<PersistedQueue> writes = [];
  bool cleared = false;

  @override
  Future<PersistedQueue?> read() async => checkpoint;

  @override
  Future<void> write(PersistedQueue queue) async {
    checkpoint = queue;
    writes.add(queue);
  }

  @override
  Future<void> clear() async {
    cleared = true;
    checkpoint = null;
  }
}
