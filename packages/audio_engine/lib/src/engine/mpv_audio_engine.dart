import 'dart:async';

import 'package:core_domain/core_domain.dart';

import 'dsp_chain.dart';
import 'mpv_player.dart';
import 'snapshot_throttler.dart';

/// [AudioEngine] implementation over an injectable native player.
final class MpvAudioEngine implements AudioEngine {
  /// Wraps [player] and throttles progress updates to [throttleInterval].
  MpvAudioEngine(
    this._player, {
    Duration throttleInterval = const Duration(milliseconds: 50),
  }) : _throttler = SnapshotThrottler(interval: throttleInterval),
       _current = _map(_player.currentSnapshot) {
    _subscription = _player.snapshots.listen(
      _onPlayerSnapshot,
      onError: _onPlayerError,
    );
  }

  final MpvPlayer _player;
  final SnapshotThrottler _throttler;
  late final StreamSubscription<MpvPlayerSnapshot> _subscription;
  PlaybackSnapshot _current = const PlaybackSnapshot.idle();
  List<AudioSourceItem> _queue = const [];
  int _queueIndex = -1;
  bool _disposed = false;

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
    final sameQueue = _sameQueue(_queue, items);
    _queue = List<AudioSourceItem>.from(items);
    _queueIndex = initialIndex.clamp(0, items.isNotEmpty ? items.length - 1 : 0);

    if (items.isEmpty) {
      await _player.clearQueue();
      _emitImmediate(const PlaybackSnapshot.idle());
      return;
    }

    if (sameQueue && startAt == Duration.zero) {
      await _player.jump(_queueIndex);
    } else {
      await _player.openAll(items, initialIndex: _queueIndex, startAt: startAt);
    }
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
    await _player.play();
    if (_current.status != PlaybackStatus.idle) {
      _emitImmediate(_patch(status: PlaybackStatus.playing));
    }
  }

  @override
  Future<void> pause() async {
    await _player.pause();
    if (_current.status != PlaybackStatus.idle) {
      _emitImmediate(_patch(status: PlaybackStatus.paused));
    }
  }

  @override
  Future<void> stop() async {
    await _player.pause();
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
    await loadQueue(_queue, initialIndex: nextIndex);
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
    await loadQueue(_queue, initialIndex: prevIndex);
    await play();
  }

  @override
  Future<void> seek(Duration position) async {
    try {
      await _player.seek(position);
    } on Object {
      // Ignore seek errors on invalid/unloaded tracks
    }
    if (_current.status != PlaybackStatus.idle) {
      _emitImmediate(_patch(position: position));
    }
  }

  @override
  Future<void> setDspChain(DspProfile profile) async {
    final chain = DspChain.fromProfile(profile);
    await _player.applyEffects(
      chain.effects,
      playbackSpeed: chain.playbackSpeed,
    );
  }

  @override
  Future<void> setAudioOutputDevice(String? deviceId) =>
      _player.setAudioDevice(deviceId);

  @override
  Future<void> dispose() async {
    if (_disposed) {
      return;
    }
    _disposed = true;
    await _subscription.cancel();
    await _throttler.dispose();
    await _player.dispose();
  }

  void _onPlayerSnapshot(MpvPlayerSnapshot snapshot) {
    if (snapshot.trackId != null) {
      final index = _queue.indexWhere((i) => i.trackId == snapshot.trackId);
      if (index >= 0) {
        _queueIndex = index;
      }
    }
    _current = _map(snapshot);
    _throttler.add(_current);
  }

  static bool _sameQueue(List<AudioSourceItem> a, List<AudioSourceItem> b) {
    if (a.length != b.length) {
      return false;
    }
    for (var i = 0; i < a.length; i++) {
      if (a[i].trackId != b[i].trackId || a[i].uri != b[i].uri) {
        return false;
      }
    }
    return true;
  }

  void _onPlayerError(Object error, StackTrace stackTrace) {
    _emitImmediate(
      PlaybackSnapshot(
        trackId: _current.trackId,
        status: PlaybackStatus.error,
        position: _current.position,
        duration: _current.duration,
        buffered: _current.buffered,
        error: error.toString(),
      ),
    );
  }

  void _emitImmediate(PlaybackSnapshot snapshot) {
    _current = snapshot;
    _throttler.add(snapshot, immediate: true);
  }

  PlaybackSnapshot _patch({PlaybackStatus? status, Duration? position}) =>
      PlaybackSnapshot(
        trackId: _current.trackId,
        status: status ?? _current.status,
        position: position ?? _current.position,
        duration: _current.duration,
        buffered: _current.buffered,
        error: _current.error,
      );

  static PlaybackSnapshot _map(MpvPlayerSnapshot snapshot) {
    if (snapshot.error != null) {
      return PlaybackSnapshot(
        trackId: snapshot.trackId,
        status: PlaybackStatus.error,
        position: snapshot.position,
        duration: snapshot.duration,
        buffered: snapshot.buffered,
        error: snapshot.error,
      );
    }
    return PlaybackSnapshot(
      trackId: snapshot.trackId,
      status: switch (snapshot.phase) {
        MpvPlaybackPhase.idle => PlaybackStatus.idle,
        MpvPlaybackPhase.loading ||
        MpvPlaybackPhase.buffering => PlaybackStatus.loading,
        MpvPlaybackPhase.playing => PlaybackStatus.playing,
        MpvPlaybackPhase.paused => PlaybackStatus.paused,
        MpvPlaybackPhase.completed => PlaybackStatus.completed,
      },
      position: snapshot.position,
      duration: snapshot.duration,
      buffered: snapshot.buffered,
    );
  }
}
