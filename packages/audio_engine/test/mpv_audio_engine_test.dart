import 'dart:async';

import 'package:audio_engine/src/engine/mpv_audio_engine.dart';
import 'package:audio_engine/src/engine/mpv_player.dart';
import 'package:core_domain/core_domain.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late FakeMpvPlayer playerA;
  late FakeMpvPlayer playerB;
  late MpvAudioEngine engine;

  setUp(() {
    playerA = FakeMpvPlayer();
    playerB = FakeMpvPlayer();
    engine = MpvAudioEngine(
      playerA,
      playerB: playerB,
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

    // Selected item loaded atomically on active deck; nothing to preload
    // (it is the last track).
    expect(playerA.openAtomicCalls, 1);
    expect(playerB.openAtomicCalls, 0);
    expect(playerA.openCalls, 0);
    expect(playerA.openedAtomicItem?.trackId, 'b');
    expect(playerA.openedAtomicPlay, isFalse);
    expect(playerA.openedStartAt, const Duration(seconds: 42));
    expect(engine.currentState.trackId, 'b');
    expect(engine.currentState.position, const Duration(seconds: 42));
    expect(engine.currentState.status, PlaybackStatus.loading);
  });

  test('single-track load uses atomic openItemAtomic (no playlist churn)', () async {
    await engine.loadQueue(
      [AudioSourceItem(trackId: 'only', uri: Uri.file('/only.flac'))],
      startAt: const Duration(seconds: 5),
    );

    expect(playerA.openAtomicCalls, 1);
    expect(playerB.openAtomicCalls, 0);
    expect(playerA.openCalls, 0);
    expect(playerA.openedAtomicItem?.trackId, 'only');
    expect(playerA.openedAtomicPlay, isFalse);
    expect(playerA.openedStartAt, const Duration(seconds: 5));
  });

  test('multi-track queue loads selected atomically, preloads next on standby', () async {
    final items = [
      for (var i = 0; i < 463; i++)
        AudioSourceItem(trackId: 't$i', uri: Uri.file('/music/$i.flac')),
    ];

    await engine.loadQueue(items, initialIndex: 67);

    // Active deck loads t67; standby preloads t68 for gapless.
    expect(playerA.openAtomicCalls, 1);
    expect(playerB.openAtomicCalls, 1);
    expect(playerA.openCalls, 0);
    expect(playerA.openedAtomicItem?.trackId, 't67');
    expect(playerA.openedAtomicPlay, isFalse);
    expect(playerB.openedAtomicItem?.trackId, 't68');
  });

  test('loadQueue with no items clears both decks back to idle', () async {
    await engine.loadQueue(const []);

    expect(playerA.cleared, isTrue);
    expect(playerB.cleared, isTrue);
    expect(engine.currentState.status, PlaybackStatus.idle);
    expect(engine.currentState.trackId, isNull);
  });

  test('play, pause, and seek delegate to active deck', () async {
    await engine.loadQueue([
      AudioSourceItem(trackId: 'a', uri: Uri.file('/a.flac')),
    ]);
    final seen = <PlaybackStatus>[];
    final sub = engine.stateStream.listen((s) => seen.add(s.status));

    await engine.play();
    await engine.pause();
    await engine.seek(const Duration(seconds: 12));

    expect(playerA.played, 1);
    expect(playerA.paused, 1);
    expect(playerB.played, 0);
    expect(playerB.paused, 0);
    expect(playerA.sought, const Duration(seconds: 12));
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

    playerA.emit(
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
    playerA.emit(const MpvPlayerSnapshot(phase: MpvPlaybackPhase.buffering));
    await Future<void>.delayed(const Duration(milliseconds: 15));
    expect(engine.currentState.status, PlaybackStatus.loading);

    playerA.emit(
      const MpvPlayerSnapshot(
        phase: MpvPlaybackPhase.completed,
        position: Duration(minutes: 3),
        duration: Duration(minutes: 3),
      ),
    );
    await Future<void>.delayed(const Duration(milliseconds: 15));
    expect(engine.currentState.status, PlaybackStatus.completed);
  });

  test('guards bogus completed-at-zero-duration as probing/loading', () async {
    playerA.emit(
      const MpvPlayerSnapshot(
        trackId: 'vbr',
        phase: MpvPlaybackPhase.completed,
        position: Duration.zero,
        duration: Duration.zero,
      ),
    );
    await Future<void>.delayed(const Duration(milliseconds: 15));

    expect(engine.currentState.status, PlaybackStatus.loading);
    expect(engine.currentState.trackId, 'vbr');
  });

  test('player errors surface as an error snapshot', () async {
    playerA.emit(
      const MpvPlayerSnapshot(phase: MpvPlaybackPhase.idle, error: 'boom'),
    );
    await Future<void>.delayed(const Duration(milliseconds: 15));

    expect(engine.currentState.status, PlaybackStatus.error);
    expect(engine.currentState.error, 'boom');
  });

  test('setDspChain maps the profile to both decks', () async {
    await engine.setDspChain(
      const DspProfile(
        eqBands: [EqBand(frequencyHz: 1000, gainDb: 3)],
        limiter: true,
        playbackSpeed: 1.1,
      ),
    );

    expect(playerA.effects, hasLength(2));
    expect(playerA.effects.first, isA<MpvEqEffect>());
    expect(playerA.effects.last, isA<MpvLimiterEffect>());
    expect(playerA.playbackSpeed, 1.1);
    expect(playerB.effects, hasLength(2));
    expect(playerB.playbackSpeed, 1.1);
  });

  test('setAudioOutputDevice delegates to both decks', () async {
    await engine.setAudioOutputDevice('alsa/pipewire');
    await engine.setAudioOutputDevice(null);

    expect(playerA.devices, ['alsa/pipewire', null]);
    expect(playerB.devices, ['alsa/pipewire', null]);
  });

  test('dispose releases both players and closes the stream', () async {
    final done = expectLater(engine.stateStream, emitsThrough(emitsDone));

    await engine.dispose();

    expect(playerA.disposed, isTrue);
    expect(playerB.disposed, isTrue);
    await done;
  });

  test('loadQueue loads selected item atomically when queue unchanged', () async {
    final items = [
      AudioSourceItem(trackId: 'a', uri: Uri.file('/a.flac')),
      AudioSourceItem(trackId: 'b', uri: Uri.file('/b.flac')),
    ];
    await engine.loadQueue(items, initialIndex: 0);
    // a on active deck, b preloaded on standby.
    expect(playerA.openAtomicCalls, 1);
    expect(playerB.openAtomicCalls, 1);
    expect(playerA.openCalls, 0);
    expect(playerB.openCalls, 0);

    await engine.loadQueue(items, initialIndex: 1);
    // b on active deck (was standby, now active after loadQueue resets).
    expect(playerA.openCalls, 0);
    expect(playerA.openAtomicCalls, 2);
    expect(playerA.openedAtomicItem?.trackId, 'b');
    expect(engine.currentState.trackId, 'b');
  });

  test('gapless track change crossfades decks and loads next on standby', () async {
    final items = [
      AudioSourceItem(trackId: 'a', uri: Uri.file('/a.flac')),
      AudioSourceItem(trackId: 'b', uri: Uri.file('/b.flac')),
      AudioSourceItem(trackId: 'c', uri: Uri.file('/c.flac')),
    ];
    await engine.loadQueue(items, initialIndex: 0);
    // a on active (playerA), b preloaded on standby (playerB).
    expect(playerA.openAtomicCalls, 1);
    expect(playerB.openAtomicCalls, 1);
    expect(playerA.openedAtomicItem?.trackId, 'a');
    expect(playerB.openedAtomicItem?.trackId, 'b');

    // Simulate mpv reporting natural progression to b on the active deck.
    playerA.emit(
      const MpvPlayerSnapshot(
        trackId: 'b',
        phase: MpvPlaybackPhase.playing,
      ),
    );
    await Future<void>.delayed(const Duration(milliseconds: 15));

    await engine.skipToNext();
    // Crossfade swaps roles: playerB becomes active (playing b).
    // c is preloaded on the new standby (playerA).
    expect(playerA.openAtomicCalls, 2); // a + c
    expect(playerB.openAtomicCalls, 1); // b
    expect(playerA.openedAtomicItem?.trackId, 'c');
    expect(engine.currentState.trackId, 'b');
  });
}

final class FakeMpvPlayer implements MpvPlayer {
  final _snapshots = StreamController<MpvPlayerSnapshot>.broadcast(sync: true);

  List<AudioSourceItem> openedItems = const [];
  int openCalls = 0;
  int openAtomicCalls = 0;
  AudioSourceItem? openedAtomicItem;
  bool openedAtomicPlay = true;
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
  Future<void> openItemAtomic(
    AudioSourceItem item, {
    Duration startAt = Duration.zero,
    bool play = true,
  }) async {
    openAtomicCalls++;
    openedAtomicItem = item;
    openedAtomicPlay = play;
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
  Future<void> setVolume(double volume) async {}

  @override
  Future<void> dispose() async {
    disposed = true;
    await _snapshots.close();
  }
}
