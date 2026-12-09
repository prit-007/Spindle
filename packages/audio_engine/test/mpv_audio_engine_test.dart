import 'dart:async';

import 'package:audio_engine/src/engine/mpv_audio_engine.dart';
import 'package:audio_engine/src/engine/mpv_player.dart';
import 'package:core_domain/core_domain.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late FakeMpvPlayer player;
  late MpvAudioEngine engine;

  setUp(() {
    player = FakeMpvPlayer();
    engine = MpvAudioEngine(
      player,
      throttleInterval: const Duration(milliseconds: 5),
    );
  });

  tearDown(() async {
    await engine.dispose();
  });

  test('loadQueue opens the queue and reports the initial track', () async {
    await engine.loadQueue(
      [
        AudioSourceItem(trackId: 'a', uri: Uri.file('/a.flac')),
        AudioSourceItem(trackId: 'b', uri: Uri.file('/b.flac')),
      ],
      initialIndex: 1,
      startAt: const Duration(seconds: 42),
    );

    expect(player.openedItems.map((i) => i.trackId), ['a', 'b']);
    expect(player.openedIndex, 1);
    expect(player.openedStartAt, const Duration(seconds: 42));
    expect(engine.currentState.trackId, 'b');
    expect(engine.currentState.position, const Duration(seconds: 42));
    expect(engine.currentState.status, PlaybackStatus.loading);
  });

  test('loadQueue with no items clears the engine back to idle', () async {
    await engine.loadQueue(const []);

    expect(player.cleared, isTrue);
    expect(engine.currentState.status, PlaybackStatus.idle);
    expect(engine.currentState.trackId, isNull);
  });

  test('play, pause, and seek delegate and emit immediately', () async {
    await engine.loadQueue([
      AudioSourceItem(trackId: 'a', uri: Uri.file('/a.flac')),
    ]);
    final seen = <PlaybackStatus>[];
    final sub = engine.stateStream.listen((s) => seen.add(s.status));

    await engine.play();
    await engine.pause();
    await engine.seek(const Duration(seconds: 12));

    expect(player.played, 1);
    expect(player.paused, 1);
    expect(player.sought, const Duration(seconds: 12));
    expect(seen, [
      PlaybackStatus.playing,
      PlaybackStatus.paused,
      PlaybackStatus.paused,
    ]);
    expect(engine.currentState.position, const Duration(seconds: 12));
    await sub.cancel();
  });

  test('maps player snapshots into playback snapshots', () async {
    final seen = <PlaybackSnapshot>[];
    final sub = engine.stateStream.listen(seen.add);

    player.emit(
      const MpvPlayerSnapshot(
        trackId: 'track-1',
        phase: MpvPlaybackPhase.playing,
        position: Duration(seconds: 8),
        duration: Duration(seconds: 200),
        buffered: Duration(seconds: 20),
      ),
    );
    await Future<void>.delayed(const Duration(milliseconds: 15));

    final last = seen.last;
    expect(last.trackId, 'track-1');
    expect(last.status, PlaybackStatus.playing);
    expect(last.position, const Duration(seconds: 8));
    expect(last.duration, const Duration(seconds: 200));
    expect(last.buffered, const Duration(seconds: 20));
    await sub.cancel();
  });

  test('maps buffering and completion phases', () async {
    player.emit(const MpvPlayerSnapshot(phase: MpvPlaybackPhase.buffering));
    await Future<void>.delayed(const Duration(milliseconds: 15));
    expect(engine.currentState.status, PlaybackStatus.loading);

    player.emit(const MpvPlayerSnapshot(phase: MpvPlaybackPhase.completed));
    await Future<void>.delayed(const Duration(milliseconds: 15));
    expect(engine.currentState.status, PlaybackStatus.completed);
  });

  test('player errors surface as an error snapshot', () async {
    player.emit(
      const MpvPlayerSnapshot(phase: MpvPlaybackPhase.idle, error: 'boom'),
    );
    await Future<void>.delayed(const Duration(milliseconds: 15));

    expect(engine.currentState.status, PlaybackStatus.error);
    expect(engine.currentState.error, 'boom');
  });

  test('setDspChain maps the profile to the player effect chain', () async {
    await engine.setDspChain(
      const DspProfile(
        eqBands: [EqBand(frequencyHz: 1000, gainDb: 3)],
        limiter: true,
        playbackSpeed: 1.1,
      ),
    );

    expect(player.effects, hasLength(2));
    expect(player.effects.first, isA<MpvEqEffect>());
    expect(player.effects.last, isA<MpvLimiterEffect>());
    expect(player.playbackSpeed, 1.1);
  });

  test('setAudioOutputDevice delegates null as automatic selection', () async {
    await engine.setAudioOutputDevice('alsa/pipewire');
    await engine.setAudioOutputDevice(null);

    expect(player.devices, ['alsa/pipewire', null]);
  });

  test('dispose releases the player and closes the stream', () async {
    final done = expectLater(engine.stateStream, emitsThrough(emitsDone));

    await engine.dispose();

    expect(player.disposed, isTrue);
    await done;
  });

  test('loadQueue jumps without reopening when items are unchanged', () async {
    final items = [
      AudioSourceItem(trackId: 'a', uri: Uri.file('/a.flac')),
      AudioSourceItem(trackId: 'b', uri: Uri.file('/b.flac')),
    ];
    await engine.loadQueue(items, initialIndex: 0);
    expect(player.openCalls, 1);

    await engine.loadQueue(items, initialIndex: 1);
    expect(player.openCalls, 1);
    expect(player.jumpedIndices, [1]);
    expect(engine.currentState.trackId, 'b');
  });

  test('gapless track change updates queueIndex for skipToNext', () async {
    final items = [
      AudioSourceItem(trackId: 'a', uri: Uri.file('/a.flac')),
      AudioSourceItem(trackId: 'b', uri: Uri.file('/b.flac')),
      AudioSourceItem(trackId: 'c', uri: Uri.file('/c.flac')),
    ];
    await engine.loadQueue(items, initialIndex: 0);

    player.emit(
      const MpvPlayerSnapshot(
        trackId: 'b',
        phase: MpvPlaybackPhase.playing,
      ),
    );
    await Future<void>.delayed(const Duration(milliseconds: 15));

    await engine.skipToNext();
    expect(player.jumpedIndices.last, 2);
    expect(engine.currentState.trackId, 'c');
  });
}

final class FakeMpvPlayer implements MpvPlayer {
  final _snapshots = StreamController<MpvPlayerSnapshot>.broadcast(sync: true);

  List<AudioSourceItem> openedItems = const [];
  int openCalls = 0;
  int openedIndex = 0;
  Duration openedStartAt = Duration.zero;
  final List<int> jumpedIndices = [];
  bool cleared = false;
  int played = 0;
  int paused = 0;
  Duration? sought;
  List<MpvEffect> effects = const [];
  double playbackSpeed = 1;
  final List<String?> devices = [];
  bool disposed = false;

  @override
  MpvPlayerSnapshot currentSnapshot = const MpvPlayerSnapshot.idle();

  @override
  Stream<MpvPlayerSnapshot> get snapshots => _snapshots.stream;

  void emit(MpvPlayerSnapshot snapshot) {
    currentSnapshot = snapshot;
    _snapshots.add(snapshot);
  }

  @override
  Future<void> openAll(
    List<AudioSourceItem> items, {
    int initialIndex = 0,
    Duration startAt = Duration.zero,
  }) async {
    openCalls++;
    openedItems = items;
    openedIndex = initialIndex;
    openedStartAt = startAt;
  }

  @override
  Future<void> jump(int index) async {
    jumpedIndices.add(index);
  }

  @override
  Future<void> clearQueue() async {
    cleared = true;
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
  Future<void> seek(Duration position) async {
    sought = position;
  }

  @override
  Future<void> applyEffects(
    List<MpvEffect> effects, {
    double playbackSpeed = 1,
  }) async {
    this.effects = effects;
    this.playbackSpeed = playbackSpeed;
  }

  @override
  Future<void> setAudioDevice(String? deviceId) async {
    devices.add(deviceId);
  }

  @override
  Future<void> dispose() async {
    disposed = true;
    await _snapshots.close();
  }
}
