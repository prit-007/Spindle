import 'dart:async';
import 'dart:developer' as developer;

import 'package:core_domain/core_domain.dart';
import 'package:mpv_audio_kit/mpv_audio_kit.dart';

import 'src/engine/mpv_player.dart';

/// [MpvPlayer] backed by `mpv_audio_kit` / libmpv.
///
/// Import this from the composition root, not from widgets or tests:
/// loading it pulls in the native FFI handle and event isolate.
final class MpvKitPlayer implements MpvPlayer {
  /// Creates a player, initialising libmpv on first use.
  MpvKitPlayer({PlayerApi? player}) : _player = player ?? _createPlayer() {
    _currentSnapshot = _snapshot();
    _subscriptions.addAll([
      _player.stream.playbackState.listen((_) => _publish()),
      _player.stream.position.listen((_) => _publish()),
      _player.stream.duration.listen((_) => _publish()),
      _player.stream.buffer.listen((_) => _publish()),
      _player.stream.playlist.listen((_) => _publish()),
      _player.stream.error.listen(_publishError),
    ]);
  }

  final PlayerApi _player;
  final _snapshots = StreamController<MpvPlayerSnapshot>.broadcast(sync: true);
  final _subscriptions = <StreamSubscription<Object?>>[];
  List<String> _trackIds = const [];
  late MpvPlayerSnapshot _currentSnapshot;
  bool _effectsInitialized = false;
  bool _disposed = false;

  static PlayerApi _createPlayer() {
    MpvAudioKit.ensureInitialized();
    return Player(
      configuration: const PlayerConfiguration(
        forceSeekable: true,
        hlsBitrate: HlsBitrate.max,
      ),
    );
  }

  @override
  Stream<MpvPlayerSnapshot> get snapshots => _snapshots.stream;

  @override
  MpvPlayerSnapshot get currentSnapshot => _currentSnapshot;

  static Map<String, String>? sanitizeHttpHeaders(Map<String, String> headers) {
    if (headers.isEmpty) return null;
    final sanitized = <String, String>{};
    for (final entry in headers.entries) {
      final key = entry.key.replaceAll(RegExp(r'[\r\n\x00]'), '').trim();
      final value = entry.value
          .replaceAll(RegExp(r'[\r\n\x00]'), '')
          .replaceAll(',', ';')
          .trim();
      if (key.isNotEmpty && value.isNotEmpty) {
        sanitized[key] = value;
      }
    }
    return sanitized.isEmpty ? null : sanitized;
  }

  @override
  Future<void> openAll(
    List<AudioSourceItem> items, {
    int initialIndex = 0,
    Duration startAt = Duration.zero,
  }) async {
    if (items.isEmpty) {
      await clearQueue();
      return;
    }

    _trackIds = [for (final item in items) item.trackId];
    final medias = [
      for (final item in items)
        Media(
          item.uri.toString(),
          httpHeaders: sanitizeHttpHeaders(item.headers),
          extras: {'trackId': item.trackId},
        ),
    ];
    await _player.openAll(
      medias,
      play: false,
      index: initialIndex.clamp(0, medias.length - 1),
    );
    if (startAt > Duration.zero) {
      try {
        await _player.seek(startAt);
      } on Object catch (error) {
        // Seek errors on a not-yet-ready backend are non-fatal;
        // they are logged so the Logs page can surface them.
        developer.log(
          'mpv seek failed (backend not ready): $error',
          name: 'audio_engine',
          level: 500, // DEBUG
        );
      }
    }
    _publish();
  }

  @override
  Future<void> openItemAtomic(
    AudioSourceItem item, {
    Duration startAt = Duration.zero,
    bool play = true,
  }) async {
    _trackIds = [item.trackId];
    await _player.open(
      Media(
        item.uri.toString(),
        httpHeaders: sanitizeHttpHeaders(item.headers),
        extras: {'trackId': item.trackId},
      ),
      play: false,
    );
    if (startAt > Duration.zero) {
      try {
        await _player.seek(startAt);
      } on Object {
        // Ignore seek errors if backend is not ready yet.
      }
    }
    if (play) {
      await _player.play();
    }
    _publish();
  }

  @override
  Future<void> jump(int index) async {
    await _player.jump(index);
    _publish();
  }

  @override
  Future<void> clearQueue() async {
    _trackIds = const [];
    await _player.clearPlaylist();
    _publish();
  }

  @override
  Future<void> play() async {
    await _player.play();
    _publish();
  }

  @override
  Future<void> pause() async {
    await _player.pause();
    _publish();
  }

  @override
  Future<void> seek(Duration position) async {
    try {
      await _player.seek(position);
    } on Object catch (error) {
      // Seek errors on a not-yet-ready backend are non-fatal;
      // they are logged so the Logs page can surface them.
      developer.log(
        'mpv seek failed (backend not ready): $error',
        name: 'audio_engine',
        level: 500, // DEBUG
      );
    }
    _publish();
  }

  @override
  Future<void> applyEffects(
    List<MpvEffect> effects, {
    double playbackSpeed = 1,
  }) async {
    final mpvEffects = [for (final effect in effects) _toMpvEffect(effect)];
    if (!_effectsInitialized) {
      await _player.setAudioEffects(mpvEffects);
      _effectsInitialized = true;
    } else {
      await _player.updateAudioEffects((_) => mpvEffects);
    }
    await _player.setRate(playbackSpeed);
    await _player.setPitchCorrection(true);
  }

  @override
  List<AudioOutputDevice> get availableAudioDevices {
    final devices = _player.state.output.audioDevices;
    return [
      for (final d in devices)
        AudioOutputDevice(id: d.name, description: d.description),
    ];
  }

  @override
  Future<void> setExclusiveMode(bool enabled) =>
      _player.setAudioExclusive(enabled);

  @override
  Future<void> setAudioDevice(String? deviceId) {
    if (deviceId == null || deviceId.isEmpty || deviceId == 'auto') {
      return _player.setAudioDevice(Device.auto);
    }
    return _player.setAudioDevice(
      Device(name: deviceId, description: deviceId),
    );
  }

  @override
  Future<void> setVolume(double volume) async {
    await _player.setVolume(volume.clamp(0, 1000));
    _publish();
  }

  @override
  Future<void> dispose() async {
    if (_disposed) {
      return;
    }
    _disposed = true;
    for (final subscription in _subscriptions) {
      await subscription.cancel();
    }
    await _snapshots.close();
    await _player.dispose();
  }

  void _publish() {
    if (_disposed) {
      return;
    }
    _currentSnapshot = _snapshot();
    if (!_snapshots.isClosed) {
      _snapshots.add(_currentSnapshot);
    }
  }

  void _publishError(PlayerError error) {
    if (_disposed) {
      return;
    }
    _currentSnapshot = MpvPlayerSnapshot(
      trackId: _currentSnapshot.trackId,
      phase: _phase(),
      position: _currentSnapshot.position,
      duration: _currentSnapshot.duration,
      buffered: _currentSnapshot.buffered,
      error: error.toString(),
    );
    if (!_snapshots.isClosed) {
      _snapshots.add(_currentSnapshot);
    }
  }

  MpvPlayerSnapshot _snapshot() => MpvPlayerSnapshot(
    trackId: _trackId(),
    phase: _phase(),
    position: _player.state.playback.position,
    duration: _player.state.playback.duration,
    buffered: _player.state.network.buffer,
  );

  String? _trackId() {
    final playlist = _player.state.playback.playlist;
    final extra = playlist.current?.extras?['trackId'];
    if (extra is String) {
      return extra;
    }
    final index = playlist.index;
    if (index >= 0 && index < _trackIds.length) {
      return _trackIds[index];
    }
    return null;
  }

  MpvPlaybackPhase _phase() => switch (_player.state.playbackState) {
    MpvPlaybackState.idle => MpvPlaybackPhase.idle,
    MpvPlaybackState.loading => MpvPlaybackPhase.loading,
    MpvPlaybackState.buffering => MpvPlaybackPhase.buffering,
    MpvPlaybackState.playing => MpvPlaybackPhase.playing,
    MpvPlaybackState.paused => MpvPlaybackPhase.paused,
    MpvPlaybackState.completed => MpvPlaybackPhase.completed,
  };

  static AudioEffect _toMpvEffect(MpvEffect effect) => switch (effect) {
    MpvEqEffect() => EqualizerEffect(
      frequency: effect.frequencyHz,
      gain: effect.gainDb,
      width: effect.q,
      widthType: EqualizerWidthType.q,
    ),
    MpvLoudnormEffect() => LoudnormEffect(
      i: effect.integratedLufs,
      tp: effect.truePeakDb,
      lra: effect.loudnessRangeLu,
    ),
    MpvLimiterEffect() => AlimiterEffect(limit: effect.limit),
    MpvRawEffect() => RawAudioEffect(effect.entry),
  };
}
