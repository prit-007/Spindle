import 'dart:async';
import 'dart:developer' as developer;
import 'dart:math' as math;

import 'package:core_domain/core_domain.dart';

import 'dsp_chain.dart';
import 'mpv_player.dart';
import '../../mpv_kit_player.dart';
import 'snapshot_throttler.dart';

/// How far before the end of a track the secondary deck is warmed up.
///
/// The standby deck is only created/loaded inside `crossfade + this window`,
/// so ordinary playback keeps exactly one `mpv` instance (and one
/// `AudioTrack`) alive.
const Duration _crossfadeWarmupWindow = Duration(seconds: 5);

/// [AudioEngine] implementation over an injectable native player.
///
/// Uses a dual-deck architecture for gapless playback:
/// - [_deckA] is the always-present active player.
/// - [_deckB] is a lazily created secondary deck, only instantiated when
///   crossfade is enabled and the current track enters the warm-up window.
/// - On track transition the decks crossfade (_gaplessCrossfadeDuration)
///   and swap roles, eliminating the stop/seek/load churn that caused
///   repeated AudioTrack pause/flush cycles.
final class MpvAudioEngine implements AudioEngine {
  /// Wraps [_deckA] and [_deckB] and throttles progress updates to
  /// [throttleInterval].
  ///
  /// [playerB] can be supplied pre-built (tests); production code should pass
  /// [playerBFactory] instead so the second `mpv` instance is not created
  /// until crossfade actually needs it.
  MpvAudioEngine(
    MpvPlayer playerA, {
    MpvPlayer? playerB,
    MpvPlayer Function()? playerBFactory,
    Duration throttleInterval = const Duration(milliseconds: 50),
    this.gaplessEnabled = true,
  }) : _deckA = playerA,
       _deckB = playerB,
       _createDeckB = playerBFactory ?? MpvKitPlayer.new,
       _throttler = SnapshotThrottler(interval: throttleInterval),
       _current = const PlaybackSnapshot.idle() {
    _subscriptionA = _deckA.snapshots.listen(
      (snapshot) => _onPlayerSnapshot(snapshot, deck: 'A'),
      onError: (error) => _onPlayerError(error, deck: 'A'),
    );
    final standby = _deckB;
    if (standby != null) {
      _subscriptionB = standby.snapshots.listen(
        (snapshot) => _onPlayerSnapshot(snapshot, deck: 'B'),
        onError: (error) => _onPlayerError(error, deck: 'B'),
      );
    }
  }

  final MpvPlayer _deckA;
  final MpvPlayer Function() _createDeckB;
  MpvPlayer? _deckB;
  final SnapshotThrottler _throttler;
  final bool gaplessEnabled;
  late final StreamSubscription<MpvPlayerSnapshot> _subscriptionA;
  StreamSubscription<MpvPlayerSnapshot>? _subscriptionB;

  /// The deck currently producing audio.
  MpvPlayer get _activeDeck => _activeIsA ? _deckA : _deckB!;

  /// The deck preloaded with the next track (volume at 0).
  MpvPlayer get _standbyDeck => _activeIsA ? _deckB! : _deckA;

  bool _activeIsA = true;
  PlaybackSnapshot _current = const PlaybackSnapshot.idle();
  List<AudioSourceItem> _queue = const [];
  int _queueIndex = -1;
  Timer? _crossfadeTimer;
  double _crossfadeProgress = 0.0;
  bool _preparingStandby = false;

  /// Queue index preloaded on the standby deck, or null when it holds nothing.
  int? _standbyPreparedIndex;

  /// User crossfade duration from the active [DspProfile]; zero = gapless off.
  Duration _crossfadeDuration = Duration.zero;

  DspChain? _appliedChain;
  String? _appliedChainSignature;

  @override
  Stream<PlaybackSnapshot> get stateStream => _throttler.stream;

  @override
  PlaybackSnapshot get currentState => _current;

  @override
  Future<void> loadQueue(
    List<AudioSourceItem> items, {
    int initialIndex = 0,
    Duration startAt = Duration.zero,
  }) async {
    // Cancel any in-progress crossfade.
    _cancelCrossfade();

    _queue = List<AudioSourceItem>.from(items);

    if (items.isEmpty) {
      _queueIndex = -1;
      _standbyPreparedIndex = null;
      await _deckA.clearQueue();
      await _deckB?.clearQueue();
      _emitImmediate(const PlaybackSnapshot.idle());
      return;
    }

    final index = initialIndex.clamp(0, items.length - 1);
    await _loadIndex(index, startAt: startAt);
  }

  /// Atomically loads `_queue[index]` on the active deck.
  ///
  /// The standby deck (when it exists) is paused so a skip never leaves two
  /// decoders producing audio at once.
  Future<void> _loadIndex(int index, {Duration startAt = Duration.zero}) async {
    _cancelCrossfade();
    _queueIndex = index;
    _activeIsA = true;
    final hadPreparedStandby = _standbyPreparedIndex != null;
    _standbyPreparedIndex = null;

    final selected = _queue[index];
    await _deckA.openItemAtomic(selected, startAt: startAt, play: false);
    await _deckA.setVolume(100);

    // Only pause the secondary deck when it was actually preloaded; pausing a
    // never-used standby player would wake its backend for no reason.
    final standby = _deckB;
    if (standby != null && hadPreparedStandby) {
      await standby.pause();
    }

    _emitImmediate(
      PlaybackSnapshot(
        trackId: selected.trackId,
        status: PlaybackStatus.loading,
        position: startAt,
      ),
    );
  }

  @override
  Future<void> play() async {
    await _activeDeck.play();
    if (_current.status != PlaybackStatus.idle) {
      _emitImmediate(_patch(status: PlaybackStatus.playing));
    }
  }

  @override
  Future<void> pause() async {
    await _activeDeck.pause();
    if (_current.status != PlaybackStatus.idle) {
      _emitImmediate(_patch(status: PlaybackStatus.paused));
    }
  }

  @override
  Future<void> stop() async {
    _cancelCrossfade();
    await _deckA.pause();
    await _deckB?.pause();
    _queue = const [];
    _queueIndex = -1;
    _standbyPreparedIndex = null;
    _emitImmediate(const PlaybackSnapshot.idle());
  }

  @override
  Future<void> skipToNext({
    bool automatic = true,
    RepeatMode repeatMode = RepeatMode.off,
  }) async {
    if (_queue.isEmpty) {
      return;
    }
    if (automatic && repeatMode == RepeatMode.one) {
      final idx = _queueIndex >= 0 ? _queueIndex : 0;
      await _loadIndex(idx, startAt: Duration.zero);
      await play();
      return;
    }
    if (_queue.length <= 1) {
      if (repeatMode == RepeatMode.one && _queueIndex >= 0) {
        await _loadIndex(_queueIndex, startAt: Duration.zero);
        await play();
        return;
      }
      if (repeatMode == RepeatMode.all && _queue.isNotEmpty) {
        await _loadIndex(0, startAt: Duration.zero);
        await play();
        return;
      }
      return;
    }
    final isLast = _queueIndex >= _queue.length - 1;
    if (isLast) {
      if (repeatMode == RepeatMode.all) {
        await _loadIndex(0, startAt: Duration.zero);
        await play();
        return;
      }
      return;
    }
    final nextIndex = _queueIndex + 1;
    final canSwapStandby =
        gaplessEnabled && _deckB != null && _standbyPreparedIndex == nextIndex;
    if (canSwapStandby) {
      if (_crossfadeDuration > Duration.zero) {
        await _crossfadeToStandby();
      } else {
        await _activeDeck.pause();
        _activeIsA = !_activeIsA;
        await _activeDeck.setVolume(100);
      }
      _queueIndex = nextIndex;
      _standbyPreparedIndex = null;
    } else {
      await _loadIndex(nextIndex);
    }
    await play();
  }

  @override
  Future<void> skipToPrevious() async {
    if (_queue.isEmpty) {
      return;
    }
    final prevIndex = (_queueIndex - 1).clamp(0, _queue.length - 1);
    if (prevIndex == _queueIndex) {
      return;
    }

    // Previous track: fall back to atomic load (no gapless going backward).
    await _loadIndex(prevIndex);
    await play();
  }

  @override
  Future<void> seek(Duration position) async {
    try {
      await _activeDeck.seek(position);
    } on Object catch (error) {
      // Seek errors on a not-yet-ready backend are non-fatal;
      // they are logged so the Logs page can surface them.
      developer.log(
        'mpv seek failed (backend not ready): $error',
        name: 'audio_engine',
        level: 500, // DEBUG
      );
    }
    if (_current.status != PlaybackStatus.idle) {
      _emitImmediate(_patch(position: position));
    }
  }

  @override
  Future<void> setDspChain(DspProfile profile) async {
    // Crossfade is part of the same profile but does not require a DSP flush;
    // record it before the idempotency check.
    _crossfadeDuration = profile.crossfade;

    final chain = DspChain.fromProfile(profile);
    final signature = _chainSignature(chain);
    if (signature == _appliedChainSignature) {
      // Now Playing mounts re-apply the current profile; skipping the native
      // call avoids a libmpv `af`/rate update that flushes the AudioTrack.
      return;
    }
    _appliedChainSignature = signature;
    _appliedChain = chain;

    // Apply to both decks so the standby deck is ready with the same DSP.
    await _deckA.applyEffects(
      chain.effects,
      playbackSpeed: chain.playbackSpeed,
    );
    final standby = _deckB;
    if (standby != null) {
      await standby.applyEffects(
        chain.effects,
        playbackSpeed: chain.playbackSpeed,
      );
    }
  }

  @override
  Future<void> setVolume(double volume) async {
    // User volume applies to the active deck; standby remains at 0 during
    // crossfade preparation.
    await _activeDeck.setVolume(volume.clamp(0, 1000));
  }

  String? _selectedOutputDeviceId;
  bool _exclusiveModeEnabled = false;

  /// Available audio output devices reported by the active deck.
  List<AudioOutputDevice> get availableOutputDevices =>
      _activeDeck.availableAudioDevices;

  /// Currently selected output device id (`null` / `'auto'` for system default).
  String? get selectedOutputDeviceId => _selectedOutputDeviceId;

  /// Whether exclusive / hog mode is enabled on the audio backend.
  bool get exclusiveModeEnabled => _exclusiveModeEnabled;

  @override
  Future<void> setAudioOutputDevice(String? deviceId) async {
    _selectedOutputDeviceId = deviceId;
    await _deckA.setAudioDevice(deviceId);
    await _deckB?.setAudioDevice(deviceId);
  }

  /// Toggles exclusive / hog mode (WASAPI / CoreAudio / ALSA direct) on both decks.
  Future<void> setExclusiveMode(bool enabled) async {
    _exclusiveModeEnabled = enabled;
    await _deckA.setExclusiveMode(enabled);
    await _deckB?.setExclusiveMode(enabled);
  }

  @override
  Future<void> dispose() async {
    _cancelCrossfade();
    await _subscriptionA.cancel();
    await _subscriptionB?.cancel();
    await _throttler.dispose();
    await _deckA.dispose();
    await _deckB?.dispose();
  }

  // ------------------------------------------------------------------------
  // Lazy standby deck
  // ------------------------------------------------------------------------

  /// Returns the standby deck, creating (and subscribing to) the secondary
  /// player only the first time crossfade actually needs it.
  Future<MpvPlayer> _ensureStandbyDeck() async {
    final existing = _deckB;
    if (existing != null) {
      return _standbyDeck;
    }

    final created = _createDeckB();
    _deckB = created;
    _subscriptionB = created.snapshots.listen(
      (snapshot) => _onPlayerSnapshot(snapshot, deck: 'B'),
      onError: (error) => _onPlayerError(error, deck: 'B'),
    );

    final chain = _appliedChain;
    if (chain != null) {
      await created.applyEffects(
        chain.effects,
        playbackSpeed: chain.playbackSpeed,
      );
    }
    return created;
  }

  /// Warms up the standby deck once the active track enters the warmup
  /// window (15s when crossfade is 0s, or `crossfade + 5s` when enabled).
  Future<void> _maybePrepareStandby() async {
    if (!gaplessEnabled || _preparingStandby || _crossfadeTimer != null) {
      return;
    }
    final nextIndex = _queueIndex + 1;
    if (nextIndex < 0 || nextIndex >= _queue.length) {
      return;
    }
    if (_standbyPreparedIndex == nextIndex) {
      return;
    }

    // Wait until the decoder reports a duration; before that the remaining
    // time is unknown, so preloading would eagerly create a second player.
    final duration = _current.duration;
    if (duration <= Duration.zero) {
      return;
    }
    final remaining = duration - _current.position;
    final warmupWindow = _crossfadeDuration > Duration.zero
        ? _crossfadeDuration + _crossfadeWarmupWindow
        : const Duration(seconds: 15);
    if (remaining > warmupWindow) {
      return;
    }

    _preparingStandby = true;
    try {
      final standby = await _ensureStandbyDeck();
      await standby.openItemAtomic(_queue[nextIndex], play: false);
      await standby.setVolume(0);
      _standbyPreparedIndex = nextIndex;
    } finally {
      _preparingStandby = false;
    }
  }

  @override
  Future<void> prepareNextSource(AudioSourceItem item) async {
    if (!gaplessEnabled || _preparingStandby) return;
    final nextIndex = _queueIndex + 1;
    if (nextIndex < 0 || nextIndex >= _queue.length) return;
    if (_queue[nextIndex].trackId != item.trackId) return;

    final updated = List<AudioSourceItem>.of(_queue);
    updated[nextIndex] = item;
    _queue = List<AudioSourceItem>.unmodifiable(updated);
    if (_standbyPreparedIndex == nextIndex) return;

    _preparingStandby = true;
    try {
      final standby = await _ensureStandbyDeck();
      await standby.openItemAtomic(item, play: false);
      await standby.setVolume(0);
      _standbyPreparedIndex = nextIndex;
    } finally {
      _preparingStandby = false;
    }
  }

  /// Equal-power (sin/cos) volume pair in percent for [progress] in `[0, 1]`.
  static ({double active, double standby}) equalPowerVolumes(double progress) {
    final p = progress.clamp(0.0, 1.0);
    final angle = p * math.pi * 0.5;
    return (
      active: (100.0 * math.cos(angle)).clamp(0.0, 100.0),
      standby: (100.0 * math.sin(angle)).clamp(0.0, 100.0),
    );
  }

  /// Scales [base] crossfade duration by BPM compatibility between [currentBpm]
  /// and [nextBpm] (matching tempos blend longer; clashing tempos shorten).
  static Duration bpmAwareCrossfadeDuration({
    required Duration base,
    double? currentBpm,
    double? nextBpm,
  }) {
    if (base <= Duration.zero ||
        currentBpm == null ||
        nextBpm == null ||
        currentBpm <= 0 ||
        nextBpm <= 0) {
      return base;
    }
    final ratio1 =
        math.min(currentBpm, nextBpm) / math.max(currentBpm, nextBpm);
    final ratioHalf =
        math.min(currentBpm * 2, nextBpm) / math.max(currentBpm * 2, nextBpm);
    final ratioDouble =
        math.min(currentBpm, nextBpm * 2) / math.max(currentBpm, nextBpm * 2);
    final compat = math.max(ratio1, math.max(ratioHalf, ratioDouble));

    final scale = compat >= 0.90
        ? 1.25
        : compat < 0.78
        ? 0.55
        : 1.0;
    final scaledMs = (base.inMilliseconds * scale).round().clamp(100, 12000);
    return Duration(milliseconds: scaledMs);
  }

  // ------------------------------------------------------------------------
  // Gapless crossfade
  // ------------------------------------------------------------------------

  /// Crossfade from the active deck to the standby deck over the BPM-aware
  /// effective crossfade duration.
  Future<void> _crossfadeToStandby() async {
    const steps = 20;
    final currentItem = (_queueIndex >= 0 && _queueIndex < _queue.length)
        ? _queue[_queueIndex]
        : null;
    final nextItem = (_queueIndex + 1 >= 0 && _queueIndex + 1 < _queue.length)
        ? _queue[_queueIndex + 1]
        : null;
    final effective = bpmAwareCrossfadeDuration(
      base: _crossfadeDuration,
      currentBpm: currentItem?.bpm,
      nextBpm: nextItem?.bpm,
    );
    final totalMs = effective.inMilliseconds;
    final stepDuration = totalMs <= 0
        ? 1
        : (totalMs / steps).round().clamp(1, totalMs);

    _cancelCrossfade();
    final completer = Completer<void>();

    _applyCrossfadeVolumes();

    _crossfadeTimer = Timer.periodic(Duration(milliseconds: stepDuration), (
      timer,
    ) {
      _crossfadeProgress += 1.0 / steps;
      if (_crossfadeProgress >= 1.0) {
        _completeCrossfade();
        timer.cancel();
        completer.complete();
        return;
      }
      _applyCrossfadeVolumes();
    });

    return completer.future;
  }

  void _applyCrossfadeVolumes() {
    final vols = equalPowerVolumes(_crossfadeProgress);
    // Fire-and-forget volume updates; the crossfade timer drives the ramp.
    unawaited(_activeDeck.setVolume(vols.active));
    unawaited(_standbyDeck.setVolume(vols.standby));
  }

  void _completeCrossfade() {
    _cancelCrossfade();
    // Pause the old active deck (now at 0 volume).
    unawaited(_activeDeck.pause());
    // Swap roles: standby becomes active.
    _activeIsA = !_activeIsA;
    // Ensure new active deck is at full volume.
    unawaited(_activeDeck.setVolume(100));
    _emitImmediate(_patch(status: PlaybackStatus.playing));
  }

  void _cancelCrossfade() {
    _crossfadeTimer?.cancel();
    _crossfadeTimer = null;
    _crossfadeProgress = 0.0;
  }

  // ------------------------------------------------------------------------
  // Snapshot handling
  // ------------------------------------------------------------------------

  void _onPlayerSnapshot(MpvPlayerSnapshot snapshot, {required String deck}) {
    // Only the active deck drives the public state stream.
    final isActive =
        (_activeIsA && deck == 'A') || (!_activeIsA && deck == 'B');
    if (!isActive) {
      return;
    }

    // Guard: treat bogus completed@0/0 as loading, never as end-of-file.
    final guardedStatus =
        snapshot.phase == MpvPlaybackPhase.completed &&
            snapshot.duration <= Duration.zero &&
            snapshot.position <= Duration.zero
        ? MpvPlaybackPhase.loading
        : snapshot.phase;

    final status = snapshot.error != null
        ? PlaybackStatus.error
        : switch (guardedStatus) {
            MpvPlaybackPhase.idle => PlaybackStatus.idle,
            MpvPlaybackPhase.loading ||
            MpvPlaybackPhase.buffering => PlaybackStatus.loading,
            MpvPlaybackPhase.playing => PlaybackStatus.playing,
            MpvPlaybackPhase.paused => PlaybackStatus.paused,
            MpvPlaybackPhase.completed => PlaybackStatus.completed,
          };

    _emitImmediate(
      PlaybackSnapshot(
        trackId: snapshot.trackId,
        status: status,
        position: snapshot.position,
        duration: snapshot.duration,
        buffered: snapshot.buffered,
        error: snapshot.error,
      ),
    );

    // When a crossfade is already running, it will handle the transition.
    // Do not auto-advance here; PlaybackCoordinator/QueueController decide
    // next-track behavior (repeat modes, end of queue).
    if (guardedStatus == MpvPlaybackPhase.completed &&
        _crossfadeTimer != null) {
      return;
    }

    // Warm up the next track as the playhead approaches the end.
    unawaited(_maybePrepareStandby());
  }

  void _onPlayerError(Object error, {required String deck}) {
    // Deck errors are surfaced via the snapshot stream's error field.
  }

  void _emitImmediate(PlaybackSnapshot snapshot) {
    _current = snapshot;
    _throttler.add(snapshot, immediate: true);
  }

  PlaybackSnapshot _patch({PlaybackStatus? status, Duration? position}) {
    return _current.copyWith(
      status: status ?? _current.status,
      position: position ?? _current.position,
    );
  }

  /// Stable textual identity of a compiled DSP chain, used to skip redundant
  /// native re-application when nothing changed.
  String _chainSignature(DspChain chain) => [
    chain.playbackSpeed,
    for (final effect in chain.effects) _effectSignature(effect),
  ].join('|');

  String _effectSignature(MpvEffect effect) => switch (effect) {
    MpvEqEffect(:final frequencyHz, :final gainDb, :final q) =>
      'eq:$frequencyHz:$gainDb:$q',
    MpvLoudnormEffect(
      :final integratedLufs,
      :final truePeakDb,
      :final loudnessRangeLu,
    ) =>
      'loudnorm:$integratedLufs:$truePeakDb:$loudnessRangeLu',
    MpvLimiterEffect(:final limit) => 'limiter:$limit',
    MpvRawEffect(:final entry) => 'raw:$entry',
  };
}
