import 'dart:async';

import 'package:audio_engine/src/media/audio_service_handler.dart';
import 'package:audio_service/audio_service.dart';
import 'package:core_domain/core_domain.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late FakeAudioEngine engine;
  late AudioServiceHandler handler;
  var nextCalls = 0;
  var previousCalls = 0;

  setUp(() {
    engine = FakeAudioEngine();
    handler = AudioServiceHandler(
      engine: engine,
      mediaItemFor: (trackId) => MediaItem(
        id: trackId,
        title: 'Title $trackId',
        artist: 'Artist',
        duration: const Duration(seconds: 180),
      ),
      onNext: () async => nextCalls++,
      onPrevious: () async => previousCalls++,
      currentIndex: () => 2,
    );
  });

  tearDown(() async {
    await handler.dispose();
  });

  test('publishes the engine current state on construction', () {
    expect(
      handler.playbackState.value.processingState,
      AudioProcessingState.idle,
    );
    expect(handler.mediaItem.value, isNull);
  });

  test('publishes a playing snapshot with transport controls', () {
    engine.emit(
      const PlaybackSnapshot(
        trackId: 'track-1',
        status: PlaybackStatus.playing,
        position: Duration(seconds: 12),
        duration: Duration(seconds: 180),
        buffered: Duration(seconds: 30),
      ),
    );

    final state = handler.playbackState.value;
    expect(state.processingState, AudioProcessingState.ready);
    expect(state.playing, isTrue);
    expect(state.updatePosition, const Duration(seconds: 12));
    expect(state.bufferedPosition, const Duration(seconds: 30));
    expect(state.controls.map((c) => c.action), [
      MediaAction.skipToPrevious,
      MediaAction.pause,
      MediaAction.skipToNext,
    ]);
    expect(state.systemActions, contains(MediaAction.seek));
    expect(state.queueIndex, 2);
    expect(handler.mediaItem.value?.id, 'track-1');
    expect(handler.mediaItem.value?.title, 'Title track-1');
  });

  test('publishes a paused snapshot with a play control', () {
    engine.emit(
      const PlaybackSnapshot(
        trackId: 'track-1',
        status: PlaybackStatus.paused,
        position: Duration(seconds: 12),
        duration: Duration(seconds: 180),
      ),
    );

    final state = handler.playbackState.value;
    expect(state.processingState, AudioProcessingState.ready);
    expect(state.playing, isFalse);
    expect(state.controls[1].action, MediaAction.play);
  });

  test('maps loading, completed, and error states', () {
    engine.emit(
      const PlaybackSnapshot(
        trackId: 'track-1',
        status: PlaybackStatus.loading,
      ),
    );
    expect(
      handler.playbackState.value.processingState,
      AudioProcessingState.loading,
    );

    engine.emit(
      const PlaybackSnapshot(
        trackId: 'track-1',
        status: PlaybackStatus.completed,
      ),
    );
    expect(
      handler.playbackState.value.processingState,
      AudioProcessingState.completed,
    );

    engine.emit(
      const PlaybackSnapshot(
        trackId: 'track-1',
        status: PlaybackStatus.error,
        error: 'decoder exploded',
      ),
    );
    expect(
      handler.playbackState.value.processingState,
      AudioProcessingState.error,
    );
    expect(handler.playbackState.value.errorMessage, 'decoder exploded');
  });

  test('forwards transport commands to the engine', () async {
    await handler.play();
    await handler.pause();
    await handler.seek(const Duration(seconds: 9));
    await handler.skipToNext();
    await handler.skipToPrevious();

    expect(engine.played, 1);
    expect(engine.paused, 1);
    expect(engine.sought, const Duration(seconds: 9));
    expect(nextCalls, 1);
    expect(previousCalls, 1);
  });

  test('stop pauses the engine and disables the notification', () async {
    engine.emit(
      const PlaybackSnapshot(
        trackId: 'track-1',
        status: PlaybackStatus.playing,
      ),
    );

    await handler.stop();

    expect(engine.paused, 1);
    expect(
      handler.playbackState.value.processingState,
      AudioProcessingState.idle,
    );
  });

  test(
    'exposes Android Auto browse tree and handles playFromMediaId and search',
    () async {
      String? playedMediaId;
      String? searchedQuery;

      final autoHandler = AudioServiceHandler(
        engine: engine,
        mediaItemFor: (trackId) => MediaItem(id: trackId, title: trackId),
        browseTreeProvider: () => const BrowseNode(
          id: AudioService.browsableRootId,
          title: 'Spindle',
          isBrowsable: true,
          children: [
            BrowseNode(
              id: 'cat:recent',
              title: 'Recent',
              isBrowsable: true,
              children: [
                BrowseNode(
                  id: 'track:t1',
                  title: 'Night Drive',
                  subtitle: 'Spindle',
                  isPlayable: true,
                ),
              ],
            ),
          ],
        ),
        onPlayMediaId: (id) async => playedMediaId = id,
        onSearchTracks: (query) async {
          searchedQuery = query;
          return [MediaItem(id: 'track:t1', title: 'Night Drive')];
        },
      );
      addTearDown(autoHandler.dispose);

      final rootItems = await autoHandler.getChildren(
        AudioService.browsableRootId,
      );
      expect(rootItems, hasLength(1));
      expect(rootItems.single.id, 'cat:recent');
      expect(rootItems.single.playable, isFalse);

      final recentItems = await autoHandler.getChildren('cat:recent');
      expect(recentItems, hasLength(1));
      expect(recentItems.single.id, 'track:t1');
      expect(recentItems.single.playable, isTrue);

      await autoHandler.playFromMediaId('track:t1');
      expect(playedMediaId, 'track:t1');

      final searchItems = await autoHandler.search('night');
      expect(searchedQuery, 'night');
      expect(searchItems.single.title, 'Night Drive');
    },
  );
}

final class FakeAudioEngine implements AudioEngine {
  final _state = StreamController<PlaybackSnapshot>.broadcast(sync: true);
  PlaybackSnapshot _current = const PlaybackSnapshot.idle();
  int played = 0;
  int paused = 0;
  int stopped = 0;
  int nexted = 0;
  int previoused = 0;
  Duration? sought;
  bool disposed = false;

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
  }) async {}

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
  Future<void> setDspChain(DspProfile profile) async {}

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
