import 'dart:async';

import 'package:core_domain/core_domain.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:player_app/platform_media_bridge.dart';
import 'package:smtc_windows/smtc_windows.dart' as smtc;

class _FakeAudioEngine implements AudioEngine {
  final _stateController = StreamController<PlaybackSnapshot>.broadcast();
  PlaybackSnapshot _snapshot = const PlaybackSnapshot(
    status: PlaybackStatus.idle,
    position: Duration.zero,
    buffered: Duration.zero,
    duration: Duration.zero,
  );

  @override
  Stream<PlaybackSnapshot> get stateStream => _stateController.stream;

  @override
  PlaybackSnapshot get currentState => _snapshot;

  @override
  Future<void> dispose() async => _stateController.close();

  @override
  Future<void> loadQueue(
    List<AudioSourceItem> items, {
    int initialIndex = 0,
    Duration startAt = Duration.zero,
  }) async {}

  @override
  Future<void> pause() async {
    _snapshot = _snapshot.copyWith(status: PlaybackStatus.paused);
  }

  @override
  Future<void> play() async {
    _snapshot = _snapshot.copyWith(status: PlaybackStatus.playing);
  }

  @override
  Future<void> seek(Duration position) async {}

  @override
  Future<void> setDspChain(DspProfile profile) async {}

  @override
  Future<void> setAudioOutputDevice(String? deviceId) async {}

  @override
  Future<void> setVolume(double volume) async {}

  @override
  Future<void> prepareNextSource(AudioSourceItem item) async {}

  @override
  Future<void> skipToNext({
    bool automatic = true,
    RepeatMode repeatMode = RepeatMode.off,
  }) async {}

  @override
  Future<void> skipToPrevious() async {}

  @override
  Future<void> stop() async {
    _snapshot = _snapshot.copyWith(status: PlaybackStatus.idle);
  }
}

void main() {
  test(
    'PlatformMediaBridge initializes SMTC RustLib before creating SMTCWindows',
    () async {
      final events = <String>[];
      final engine = _FakeAudioEngine();
      addTearDown(engine.dispose);

      final bridge = PlatformMediaBridge(
        engine,
        isWindowsOverride: true,
        initializeSmtc: () async {
          events.add('init_rust_lib');
          // Simulate smtc_windows failing cleanly without loading Windows DLL
          // after proving initialization ran first.
          throw StateError('simulated non-Windows runtime');
        },
        createSmtc: () {
          events.add('create_smtc');
          return smtc.SMTCWindows();
        },
      );
      addTearDown(bridge.dispose);

      await bridge.initialize();

      expect(events, ['init_rust_lib']);
    },
  );

  test('PlatformMediaBridge reports SMTC init failures via onWarning without throwing', () async {
    final warnings = <String>[];
    final engine = _FakeAudioEngine();
    addTearDown(engine.dispose);

    final bridge = PlatformMediaBridge(
      engine,
      isWindowsOverride: true,
      onWarning: warnings.add,
      initializeSmtc: () async {
        throw StateError('flutter_rust_bridge has not been initialized');
      },
    );
    addTearDown(bridge.dispose);

    await expectLater(bridge.initialize(), completes);
    expect(warnings, hasLength(1));
    expect(warnings.single, contains('SMTC'));
  });
}
