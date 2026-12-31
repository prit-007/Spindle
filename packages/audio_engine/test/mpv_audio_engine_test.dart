import 'dart:async';

import 'package:audio_engine/mpv_kit_player.dart';
import 'package:audio_engine/src/engine/mpv_audio_engine.dart';
import 'package:audio_engine/src/engine/mpv_player.dart';
import 'package:core_domain/core_domain.dart';
import 'package:flutter_test/flutter_test.dart';

/// Crossfade profile used by tests that exercise the secondary deck.
const _crossfadeProfile = DspProfile(crossfade: Duration(seconds: 2));

/// Lets queued microtasks/timers started by a snapshot handler settle.
Future<void> _settle() =>
    Future<void>.delayed(const Duration(milliseconds: 20));

MpvPlayerSnapshot _playing({
  required String trackId,
  required Duration position,
  required Duration duration,
}) => MpvPlayerSnapshot(
  trackId: trackId,
  phase: MpvPlaybackPhase.playing,
  position: position,
  duration: duration,
);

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

  test(
    'single-track load uses atomic openItemAtomic (no playlist churn)',
    () async {
      await engine.loadQueue([
        AudioSourceItem(trackId: 'only', uri: Uri.file('/only.flac')),
      ], startAt: const Duration(seconds: 5));

      expect(playerA.openAtomicCalls, 1);
      expect(playerB.openAtomicCalls, 0);
      expect(playerA.openCalls, 0);
      expect(playerA.openedAtomicItem?.trackId, 'only');
      expect(playerA.openedAtomicPlay, isFalse);
      expect(playerA.openedStartAt, const Duration(seconds: 5));
    },
  );

  test('loads the selected track atomically and only preloads the next deck '
      'once the track enters the crossfade window', () async {
    final items = [
      for (var i = 0; i < 463; i++)
        AudioSourceItem(trackId: 't$i', uri: Uri.file('/music/$i.flac')),
    ];

    await engine.setDspChain(_crossfadeProfile);
    await engine.loadQueue(items, initialIndex: 67);
    await _settle();

    // Active deck loads t67; the secondary deck is not spun up while the
    // track is far from its end (dual AudioTrack churn).
    expect(playerA.openAtomicCalls, 1);
    expect(playerA.openCalls, 0);
    expect(playerA.openedAtomicItem?.trackId, 't67');
    expect(playerA.openedAtomicPlay, isFalse);
    expect(playerB.openAtomicCalls, 0);

    // A progress snapshot inside `crossfade + warm-up` preloads t68.
    playerA.emit(
      _playing(
        trackId: 't67',
        position: const Duration(minutes: 4),
        duration: const Duration(minutes: 4, seconds: 4),
      ),
    );
    await _settle();

    expect(playerB.openAtomicCalls, 1);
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

  test('re-applying an identical DSP profile is a no-op', () async {
    const profile = DspProfile(
      eqBands: [EqBand(frequencyHz: 1000, gainDb: 3)],
      limiter: true,
      playbackSpeed: 1.1,
    );

    await engine.setDspChain(profile);
    expect(playerA.applyEffectsCalls, 1);
    expect(playerB.applyEffectsCalls, 1);

    // Same profile object again.
    await engine.setDspChain(profile);
    // A structurally equal profile with fresh list/band instances.
    await engine.setDspChain(
      const DspProfile(
        eqBands: [EqBand(frequencyHz: 1000, gainDb: 3)],
        limiter: true,
        playbackSpeed: 1.1,
      ),
    );

    expect(playerA.applyEffectsCalls, 1);
    expect(playerB.applyEffectsCalls, 1);
  });

  test('changing speed re-applies the DSP chain', () async {
    const profile = DspProfile(playbackSpeed: 1.1);
    await engine.setDspChain(profile);
    expect(playerA.applyEffectsCalls, 1);

    await engine.setDspChain(profile.copyWith(playbackSpeed: 1.25));

    expect(playerA.applyEffectsCalls, 2);
    expect(playerA.playbackSpeed, 1.25);
    expect(playerB.playbackSpeed, 1.25);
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

  test(
    'loadQueue loads selected item atomically when queue unchanged',
    () async {
      final items = [
        AudioSourceItem(trackId: 'a', uri: Uri.file('/a.flac')),
        AudioSourceItem(trackId: 'b', uri: Uri.file('/b.flac')),
      ];
      await engine.loadQueue(items, initialIndex: 0);
      // Single-deck atomic load: no playlist churn, no eager second deck.
      expect(playerA.openAtomicCalls, 1);
      expect(playerB.openAtomicCalls, 0);
      expect(playerA.openCalls, 0);
      expect(playerB.openCalls, 0);

      await engine.loadQueue(items, initialIndex: 1);
      // b is loaded atomically on the active deck.
      expect(playerA.openCalls, 0);
      expect(playerA.openAtomicCalls, 2);
      expect(playerA.openedAtomicItem?.trackId, 'b');
      expect(engine.currentState.trackId, 'b');
    },
  );

  test('gapless skip crossfades the prepared deck and preloads the following '
      'track on the new standby', () async {
    final items = [
      AudioSourceItem(trackId: 'a', uri: Uri.file('/a.flac')),
      AudioSourceItem(trackId: 'b', uri: Uri.file('/b.flac')),
      AudioSourceItem(trackId: 'c', uri: Uri.file('/c.flac')),
    ];
    await engine.setDspChain(_crossfadeProfile);
    await engine.loadQueue(items, initialIndex: 0);
    // a on active deck; standby not created far from the end.
    expect(playerA.openAtomicCalls, 1);
    expect(playerB.openAtomicCalls, 0);
    expect(playerA.openedAtomicItem?.trackId, 'a');

    // Enter the crossfade window -> b is preloaded on the standby.
    playerA.emit(
      _playing(
        trackId: 'a',
        position: const Duration(seconds: 194),
        duration: const Duration(seconds: 200),
      ),
    );
    await _settle();
    expect(playerB.openAtomicCalls, 1);
    expect(playerB.openedAtomicItem?.trackId, 'b');

    await engine.skipToNext();
    // Crossfade swaps roles: playerB becomes active and starts playing b.
    expect(playerB.played, 1);
    playerB.emit(
      _playing(
        trackId: 'b',
        position: Duration.zero,
        duration: const Duration(seconds: 105),
      ),
    );
    await _settle();
    expect(engine.currentState.trackId, 'b');

    // b nears its end -> c is preloaded on the new standby (playerA).
    playerB.emit(
      _playing(
        trackId: 'b',
        position: const Duration(seconds: 100),
        duration: const Duration(seconds: 105),
      ),
    );
    await _settle();

    expect(playerA.openAtomicCalls, 2); // a + c
    expect(playerA.openedAtomicItem?.trackId, 'c');
  });

  test('keeps a single deck when crossfade is disabled', () async {
    var created = 0;
    final singleDeckEngine = MpvAudioEngine(
      FakeMpvPlayer(),
      playerBFactory: () {
        created++;
        return FakeMpvPlayer();
      },
      throttleInterval: const Duration(milliseconds: 5),
    );
    addTearDown(singleDeckEngine.dispose);

    final items = [
      AudioSourceItem(trackId: 'a', uri: Uri.file('/a.flac')),
      AudioSourceItem(trackId: 'b', uri: Uri.file('/b.flac')),
      AudioSourceItem(trackId: 'c', uri: Uri.file('/c.flac')),
    ];
    await singleDeckEngine.loadQueue(items, initialIndex: 0);
    await singleDeckEngine.skipToNext();
    await singleDeckEngine.skipToNext();

    expect(created, 0, reason: 'crossfade off must never create a second deck');
  });

  test(
    'lazily creates the secondary deck only inside the crossfade window',
    () async {
      final a = FakeMpvPlayer();
      final b = FakeMpvPlayer();
      var created = 0;
      final lazyEngine = MpvAudioEngine(
        a,
        playerBFactory: () {
          created++;
          return b;
        },
        throttleInterval: const Duration(milliseconds: 5),
      );
      addTearDown(lazyEngine.dispose);

      await lazyEngine.setDspChain(_crossfadeProfile);
      await lazyEngine.loadQueue([
        AudioSourceItem(trackId: 'a', uri: Uri.file('/a.flac')),
        AudioSourceItem(trackId: 'b', uri: Uri.file('/b.flac')),
      ]);
      await _settle();
      expect(created, 0);

      // Far from the end: still one deck.
      a.emit(
        _playing(
          trackId: 'a',
          position: const Duration(seconds: 10),
          duration: const Duration(seconds: 200),
        ),
      );
      await _settle();
      expect(created, 0);

      // Inside the window: the secondary deck is created and preloaded.
      a.emit(
        _playing(
          trackId: 'a',
          position: const Duration(seconds: 194),
          duration: const Duration(seconds: 200),
        ),
      );
      await _settle();

      expect(created, 1);
      expect(b.openAtomicCalls, 1);
      expect(b.openedAtomicItem?.trackId, 'b');
      expect(lazyEngine.currentState.trackId, 'a');
    },
  );

  test('C1: gapless mode (crossfade=zero) produces zero volume-ramp calls on skipToNext', () async {
    await engine.setDspChain(const DspProfile(crossfade: Duration.zero));
    await engine.loadQueue([
      AudioSourceItem(trackId: 'a', uri: Uri.file('/a.flac')),
      AudioSourceItem(trackId: 'b', uri: Uri.file('/b.flac')),
    ], initialIndex: 0);
    playerA.volumeRamps.clear();
    playerB.volumeRamps.clear();

    await engine.skipToNext();

    expect(playerA.volumeRamps.where((v) => v < 100.0), isEmpty);
    expect(playerB.volumeRamps, isEmpty);
    expect(playerA.openedAtomicItem?.trackId, 'b');
  });

  test(
    'C1: crossfade mode ramps volume over configured crossfade duration',
    () async {
      await engine.setDspChain(
        const DspProfile(crossfade: Duration(milliseconds: 200)),
      );
      await engine.loadQueue([
        AudioSourceItem(trackId: 'a', uri: Uri.file('/a.flac')),
        AudioSourceItem(trackId: 'b', uri: Uri.file('/b.flac')),
      ], initialIndex: 0);
      // Warm up standby deck inside crossfade window.
      playerA.emit(
        _playing(
          trackId: 'a',
          position: const Duration(seconds: 199),
          duration: const Duration(seconds: 200),
        ),
      );
      await _settle();
      playerA.volumeRamps.clear();
      playerB.volumeRamps.clear();

      final sw = Stopwatch()..start();
      await engine.skipToNext();
      sw.stop();

      expect(playerA.volumeRamps.length, greaterThanOrEqualTo(10));
      expect(playerB.volumeRamps.length, greaterThanOrEqualTo(10));
      expect(sw.elapsedMilliseconds, greaterThanOrEqualTo(150));
    },
  );

  test('standby deck warms up 15s before end even when crossfade is 0s and swaps seamlessly', () async {
    await engine.setDspChain(const DspProfile(crossfade: Duration.zero));
    await engine.loadQueue([
      AudioSourceItem(trackId: 'a', uri: Uri.file('/a.flac')),
      AudioSourceItem(
        trackId: 'b',
        uri: Uri.parse('https://stream.example/b.opus'),
        isRemote: true,
      ),
    ], initialIndex: 0);
    expect(playerB.openAtomicCalls, 0);

    // Entering 15s pre-warm window triggers standby open even at 0s crossfade.
    playerA.emit(
      _playing(
        trackId: 'a',
        position: const Duration(seconds: 186),
        duration: const Duration(seconds: 200),
      ),
    );
    await _settle();

    expect(playerB.openAtomicCalls, 1);
    expect(playerB.openedAtomicItem?.trackId, 'b');
    expect(playerB.openedAtomicPlay, isFalse);

    await engine.skipToNext();
    expect(playerB.played, greaterThanOrEqualTo(1));
  });

  test('equal-power crossfade uses sin/cos power curve and BPM-aware duration scaling', () {
    expect(MpvAudioEngine.equalPowerVolumes(0.5).active, closeTo(70.71, 0.5));
    expect(MpvAudioEngine.equalPowerVolumes(0.5).standby, closeTo(70.71, 0.5));

    final matched = MpvAudioEngine.bpmAwareCrossfadeDuration(
      base: const Duration(seconds: 4),
      currentBpm: 120,
      nextBpm: 122,
    );
    final clashed = MpvAudioEngine.bpmAwareCrossfadeDuration(
      base: const Duration(seconds: 4),
      currentBpm: 120,
      nextBpm: 82,
    );
    expect(matched.inMilliseconds, greaterThan(4000));
    expect(clashed.inMilliseconds, lessThan(4000));
  });
  test('exposes availableOutputDevices, selectedOutputDeviceId, and setExclusiveMode', () async {
    playerA.mockDevices = const [
      AudioOutputDevice(id: 'auto', description: 'Autoselect device'),
      AudioOutputDevice(id: 'pipewire/dac', description: 'USB DAC'),
    ];
    expect(engine.availableOutputDevices, hasLength(2));
    await engine.setAudioOutputDevice('pipewire/dac');
    expect(engine.selectedOutputDeviceId, 'pipewire/dac');
    expect(playerA.devices, contains('pipewire/dac'));

    await engine.setExclusiveMode(true);
    expect(engine.exclusiveModeEnabled, isTrue);
    expect(playerA.exclusiveModes, [true]);
  });

  test(
    'MpvKitPlayer.sanitizeHttpHeaders strips commas and control chars for mpv',
    () {
      expect(MpvKitPlayer.sanitizeHttpHeaders(const {}), isNull);
      final cleaned = MpvKitPlayer.sanitizeHttpHeaders(const {
        'User-Agent': 'com.google.ios.youtube/20.10.4 (iPhone16,2; U; CPU iOS 18_3_2 like Mac OS X;)\r\n',
        'Accept': 'audio/mp4, */*\x00',
      });
      expect(cleaned, isNotNull);
      expect(cleaned!['User-Agent'], isNot(contains(',')));
      expect(cleaned['User-Agent'], isNot(contains('\r')));
      expect(cleaned['User-Agent'], isNot(contains('\n')));
      expect(cleaned['Accept'], isNot(contains(',')));
      expect(cleaned['Accept'], isNot(contains('\x00')));
    },
  );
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
  int applyEffectsCalls = 0;
  double playbackSpeed = 1;
  final List<String?> devices = [];
  final List<bool> exclusiveModes = [];
  List<AudioOutputDevice> mockDevices = const [];
  final List<double> volumeRamps = [];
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
    applyEffectsCalls++;
    this.effects = effects;
    this.playbackSpeed = playbackSpeed;
  }

  @override
  List<AudioOutputDevice> get availableAudioDevices => mockDevices;

  @override
  Future<void> setExclusiveMode(bool enabled) async {
    exclusiveModes.add(enabled);
  }

  @override
  Future<void> setAudioDevice(String? deviceId) async {
    devices.add(deviceId);
  }

  @override
  Future<void> setVolume(double volume) async {
    volumeRamps.add(volume);
  }

  @override
  Future<void> dispose() async {
    disposed = true;
    await _snapshots.close();
  }
}
