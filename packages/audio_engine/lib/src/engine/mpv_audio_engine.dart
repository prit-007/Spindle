import 'dart:async';
import 'dart:developer' as developer;

import 'package:core_domain/core_domain.dart';

import 'dsp_chain.dart';
import 'mpv_player.dart';
import '../../mpv_kit_player.dart';
import 'snapshot_throttler.dart';

/// Crossfade duration between tracks during gapless playback.
const Duration _gaplessCrossfadeDuration = Duration(milliseconds: 400);

/// [AudioEngine] implementation over an injectable native player.
///
/// Uses a dual-deck architecture for gapless playback:
/// - [_deckA] and [_deckB] are two independent [MpvPlayer] instances.
/// - While one deck plays, the other is preloaded with the next track at
///   zero volume.
/// - On track transition, the decks crossfade (_gaplessCrossfadeDuration)
///   and swap roles, eliminating the stop/seek/load churn that caused
///   repeated AudioTrack pause/flush cycles.
final class MpvAudioEngine implements AudioEngine {
  /// Wraps [_deckA] and [_deckB] and throttles progress updates to
  /// [throttleInterval].
  MpvAudioEngine(
    MpvPlayer playerA, {
    MpvPlayer? playerB,
    Duration throttleInterval = const Duration(milliseconds: 50),
    this._gaplessEnabled = true,
  })  : _deckA = playerA,
        _deckB = playerB ?? MpvKitPlayer(),
        _throttler = SnapshotThrottler(interval: throttleInterval),
        _current = const PlaybackSnapshot.idle() {
    _subscriptionA = _deckA.snapshots.listen(
      (snapshot) => _onPlayerSnapshot(snapshot, deck: 'A'),
      onError: (error) => _onPlayerError(error, deck: 'A'),
    );
    _subscriptionB = _deckB.snapshots.listen(
      (snapshot) => _onPlayerSnapshot(snapshot, deck: 'B'),
      onError: (error) => _onPlayerError(error, deck: 'B'),
    );
  }

  final MpvPlayer _deckA;
  final MpvPlayer _deckB;
  final SnapshotThrottler _throttler;
  final bool _gaplessEnabled;
  late final StreamSubscription<MpvPlayerSnapshot> _subscriptionA;
  late final StreamSubscription<MpvPlayerSnapshot> _subscriptionB;

  /// The deck currently producing audio.
  MpvPlayer get _activeDeck => _activeIsA ? _deckA : _deckB;

  /// The deck preloaded with the next track (volume at 0).
  MpvPlayer get _standbyDeck => _activeIsA ? _deckB : _deckA;

  bool _activeIsA = true;
  PlaybackSnapshot _current = const PlaybackSnapshot.idle();
  List<AudioSourceItem> _queue = const [];
  int _queueIndex = -1;
  Timer? _crossfadeTimer;
  double _crossfadeProgress = 0.0;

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
    _queueIndex = initialIndex.clamp(0, items.isNotEmpty ? items.length - 1 : 0);

    if (items.isEmpty) {
      await _deckA.clearQueue();
      await _deckB.clearQueue();
      _emitImmediate(const PlaybackSnapshot.idle());
      return;
    }

    final selected = items[_queueIndex];

    // Load the selected track on the active deck.
    await _activeDeck.openItemAtomic(
      selected,
      startAt: startAt,
      play: false,
    );
    await _activeDeck.setVolume(100);

    // Preload the next track on the standby deck for gapless playback.
    if (_gaplessEnabled && _queueIndex + 1 < items.length) {
      final next = items[_queueIndex + 1];
      await _standbyDeck.openItemAtomic(next, play: false);
      await _standbyDeck.setVolume(0);
    }

    _activeIsA = true; // Reset: active deck is A after a fresh load.
    _emitImmediate(
      PlaybackSnapshot(
        trackId: items[_queueIndex].trackId,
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
    await _deckB.pause();
    _queue = const [];
    _queueIndex = -1;
    _emitImmediate(const PlaybackSnapshot.idle());
  }

  @override
  Future<void> skipToNext() async {
    if (_queue.isEmpty) {
      return;
    }
    final nextIndex = (_queueIndex + 1).clamp(0, _queue.length - 1);
    if (nextIndex == _queueIndex) {
      return;
    }

    if (_gaplessEnabled && _queueIndex + 1 < _queue.length) {
      // Gapless transition: crossfade from active to standby deck.
      await _crossfadeToStandby();
      // After crossfade, the previous standby becomes active and is already
      // playing the next track. Load the following track on the new standby.
      _queueIndex = nextIndex;
      if (_queueIndex + 1 < _queue.length) {
        final following = _queue[_queueIndex + 1];
        await _standbyDeck.openItemAtomic(following, play: false);
        await _standbyDeck.setVolume(0);
      }
    } else {
      // Fall back to atomic load.
      await loadQueue(_queue, initialIndex: nextIndex);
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
    await loadQueue(_queue, initialIndex: prevIndex);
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
    final chain = DspChain.fromProfile(profile);
    // Apply to both decks so the standby deck is ready with the same DSP.
    await _deckA.applyEffects(chain.effects, playbackSpeed: chain.playbackSpeed);
    await _deckB.applyEffects(chain.effects, playbackSpeed: chain.playbackSpeed);
  }

  @override
  Future<void> setVolume(double volume) async {
    // User volume applies to the active deck; standby remains at 0 during
    // crossfade preparation.
    await _activeDeck.setVolume(volume.clamp(0, 1000));
  }

  @override
  Future<void> setAudioOutputDevice(String? deviceId) =>
      Future.wait([
        _deckA.setAudioDevice(deviceId),
        _deckB.setAudioDevice(deviceId),
      ]);

  @override
  Future<void> dispose() async {
    _cancelCrossfade();
    await _subscriptionA.cancel();
    await _subscriptionB.cancel();
    await _throttler.dispose();
    await _deckA.dispose();
    await _deckB.dispose();
  }

  // ------------------------------------------------------------------------
  // Gapless crossfade
  // ------------------------------------------------------------------------

  /// Crossfade from the active deck to the standby deck over
  /// [_gaplessCrossfadeDuration].
  ///
  /// Returns a [Future] that completes when the crossfade finishes and the
  /// decks have swapped roles.
  Future<void> _crossfadeToStandby() async {
    const steps = 20;
    final stepDuration = (_gaplessCrossfadeDuration.inMilliseconds / steps).round();

    _cancelCrossfade();
    final completer = Completer<void>();

    _applyCrossfadeVolumes();

    _crossfadeTimer = Timer.periodic(
      Duration(milliseconds: stepDuration),
      (timer) {
        _crossfadeProgress += 1.0 / steps;
        if (_crossfadeProgress >= 1.0) {
          _completeCrossfade();
          timer.cancel();
          completer.complete();
          return;
        }
        _applyCrossfadeVolumes();
      },
    );

    return completer.future;
  }

  void _applyCrossfadeVolumes() {
    final activeVol = (100 * (1.0 - _crossfadeProgress)).clamp(0.0, 100.0);
    final standbyVol = (100 * _crossfadeProgress).clamp(0.0, 100.0);
    // Fire-and-forget volume updates; the crossfade timer drives the ramp.
    unawaited(_activeDeck.setVolume(activeVol));
    unawaited(_standbyDeck.setVolume(standbyVol));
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
    final isActive = (_activeIsA && deck == 'A') || (!_activeIsA && deck == 'B');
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

    // Auto-advance on end-of-file from the active deck, unless a crossfade
    // is already in progress (the crossfade will handle the transition).
    if (guardedStatus == MpvPlaybackPhase.completed &&
        snapshot.duration > Duration.zero &&
        _crossfadeTimer == null) {
      unawaited(skipToNext());
    }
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

}
