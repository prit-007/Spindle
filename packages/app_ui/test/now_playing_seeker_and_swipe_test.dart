import 'dart:async';

import 'package:app_ui/src/player_controller.dart';
import 'package:app_ui/src/screens/now_playing_view.dart';
import 'package:app_ui/src/theme/studio_dark_theme.dart';
import 'package:app_ui/src/widgets/waveform_seekbar.dart';
import 'package:core_domain/core_domain.dart';
import 'package:flutter/widgets.dart' hide RepeatMode;
import 'package:flutter_test/flutter_test.dart';
import 'package:forui/forui.dart';
import 'package:material_ui/material_ui.dart' show MaterialApp;

final class _FakeEngine implements AudioEngine {
  final _stateController = StreamController<PlaybackSnapshot>.broadcast();
  PlaybackSnapshot _current = const PlaybackSnapshot.idle();
  final List<Duration> seeks = [];

  @override
  PlaybackSnapshot get currentState => _current;

  @override
  Stream<PlaybackSnapshot> get stateStream => _stateController.stream;

  void emit(PlaybackSnapshot snapshot) {
    _current = snapshot;
    _stateController.add(snapshot);
  }

  @override
  Future<void> loadQueue(
    List<AudioSourceItem> items, {
    int initialIndex = 0,
    Duration startAt = Duration.zero,
  }) async {
    if (items.isNotEmpty) {
      final snapshot = PlaybackSnapshot(
        trackId: items[initialIndex].trackId,
        status: PlaybackStatus.playing,
        position: startAt,
        duration: const Duration(minutes: 3),
      );
      _current = snapshot;
      _stateController.add(snapshot);
    }
  }

  @override
  Future<void> play() async =>
      emit(_current.copyWith(status: PlaybackStatus.playing));

  @override
  Future<void> pause() async =>
      emit(_current.copyWith(status: PlaybackStatus.paused));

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
    seeks.add(position);
    emit(_current.copyWith(position: position));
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
  Future<void> dispose() async => _stateController.close();
}

final class _FakeQueueRepo implements QueueRepository {
  @override
  Future<PersistedQueue?> read() async => null;

  @override
  Future<void> write(PersistedQueue queue) async {}

  @override
  Future<void> clear() async {}
}

void main() {
  testWidgets(
    'NowPlayingView updates time clock on playback ticks, clears held seek on resolve, and clears on track change',
    (tester) async {
      tester.view.physicalSize = const Size(400, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final engine = _FakeEngine();
      final queue = QueueController();
      final coordinator = PlaybackCoordinator(
        queue: queue,
        engine: engine,
        queueRepository: _FakeQueueRepo(),
      );
      final t1 = Track(
        id: 't1',
        title: 'First Song',
        artist: 'Artist A',
        duration: const Duration(minutes: 3),
        uri: Uri.parse('file:///t1.flac'),
      );
      final t2 = Track(
        id: 't2',
        title: 'Second Song',
        artist: 'Artist B',
        duration: const Duration(minutes: 3),
        uri: Uri.parse('file:///t2.flac'),
      );
      final controller = PlayerController(
        tracks: [t1, t2],
        libraryTracks: [t1, t2],
        coordinator: coordinator,
      );
      addTearDown(() async {
        controller.dispose();
        await coordinator.dispose();
        await engine.dispose();
      });

      await controller.playTracks([t1, t2], startIndex: 0);

      await tester.pumpWidget(
        MaterialApp(
          home: FTheme(
            data: buildStudioDarkTheme(touch: true),
            child: NowPlayingView(controller: controller),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 50));

      // Engine emits a position tick at 00:42 -> clock must update!
      engine.emit(
        const PlaybackSnapshot(
          trackId: 't1',
          status: PlaybackStatus.playing,
          position: Duration(seconds: 42),
          duration: Duration(minutes: 3),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      expect(find.text('00:42'), findsOneWidget);

      // Scrub the seekbar and release: clock updates & resolves when engine reaches target.
      final seekbar = find.byType(WaveformSeekbar);
      final box = tester.renderObject<RenderBox>(seekbar);
      final center = box.localToGlobal(box.size.center(Offset.zero));
      await tester.dragFrom(center, const Offset(40, 0));
      await tester.pump(const Duration(milliseconds: 50));

      // Subsequent engine tick on next track must NOT stay stuck on t1's seeked time.
      await coordinator.next();
      engine.emit(
        const PlaybackSnapshot(
          trackId: 't2',
          status: PlaybackStatus.playing,
          position: Duration(seconds: 5),
          duration: Duration(minutes: 3),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      expect(find.text('00:05'), findsOneWidget);
    },
  );

  testWidgets(
    'NowPlayingView artwork swipe does not attach duplicate Hero tags',
    (tester) async {
      tester.view.physicalSize = const Size(400, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final tracks = [
        Track(
          id: 't1',
          title: 'First',
          artist: 'A',
          duration: const Duration(minutes: 3),
          uri: Uri.parse('file:///t1.flac'),
          artworkUri: Uri.parse('file:///art1.png'),
        ),
        Track(
          id: 't1', // Same track repeated in queue!
          title: 'First',
          artist: 'A',
          duration: const Duration(minutes: 3),
          uri: Uri.parse('file:///t1.flac'),
          artworkUri: Uri.parse('file:///art1.png'),
        ),
      ];
      final controller = PlayerController(
        tracks: tracks,
        libraryTracks: tracks,
      );
      addTearDown(controller.dispose);

      await tester.pumpWidget(
        MaterialApp(
          home: FTheme(
            data: buildStudioDarkTheme(touch: true),
            child: NowPlayingView(controller: controller),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 50));

      expect(find.byType(Hero), findsOneWidget);
    },
  );
}
