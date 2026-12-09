import 'dart:async';

import 'package:audio_service/audio_service.dart';
import 'package:core_domain/core_domain.dart';

/// Bridges the pure [AudioEngine] to the operating system media session.
///
/// Android uses this for its foreground notification and hardware media keys;
/// Linux, Windows, and macOS use the same stream for MPRIS/SMTC integration.
final class AudioServiceHandler extends BaseAudioHandler {
  /// Creates a handler and starts mirroring [engine.stateStream].
  AudioServiceHandler({
    required AudioEngine engine,
    required MediaItem Function(String trackId) mediaItemFor,
    Future<void> Function()? onNext,
    Future<void> Function()? onPrevious,
    int? Function()? currentIndex,
  }) : this._(engine, mediaItemFor, onNext, onPrevious, currentIndex);

  AudioServiceHandler._(
    this._engine,
    this._mediaItemFor,
    this._onNext,
    this._onPrevious,
    this._currentIndex,
  ) {
    _publish(_engine.currentState);
    _subscription = _engine.stateStream.listen(_publish);
  }

  final AudioEngine _engine;
  final MediaItem Function(String trackId) _mediaItemFor;
  final Future<void> Function()? _onNext;
  final Future<void> Function()? _onPrevious;
  final int? Function()? _currentIndex;
  late final StreamSubscription<PlaybackSnapshot> _subscription;
  String? _lastTrackId;
  bool _disposed = false;

  @override
  Future<void> play() async {
    await _engine.play();
    _publish(_engine.currentState);
  }

  @override
  Future<void> pause() async {
    await _engine.pause();
    _publish(_engine.currentState);
  }

  @override
  Future<void> seek(Duration position) async {
    await _engine.seek(position);
    _publish(_engine.currentState);
  }

  @override
  Future<void> skipToNext() async {
    await _onNext?.call();
  }

  @override
  Future<void> skipToPrevious() async {
    await _onPrevious?.call();
  }

  @override
  Future<void> stop() async {
    await _engine.pause();
    if (!_disposed) {
      playbackState.add(
        playbackState.value.copyWith(
          processingState: AudioProcessingState.idle,
          playing: false,
          controls: const [],
        ),
      );
    }
  }

  /// Stops mirroring the engine and closes the media-session subjects.
  Future<void> dispose() async {
    if (_disposed) {
      return;
    }
    _disposed = true;
    await _subscription.cancel();
    await playbackState.close();
    await mediaItem.close();
  }

  void _publish(PlaybackSnapshot snapshot) {
    if (_disposed) {
      return;
    }
    final status = snapshot.status;
    final idle = status == PlaybackStatus.idle;
    final controls = idle
        ? const <MediaControl>[]
        : <MediaControl>[
            MediaControl.skipToPrevious,
            snapshot.isPlaying ? MediaControl.pause : MediaControl.play,
            MediaControl.skipToNext,
          ];

    playbackState.add(
      PlaybackState(
        processingState: _processingState(status),
        playing: snapshot.isPlaying,
        controls: controls,
        androidCompactActionIndices: controls.isEmpty ? null : const [0, 1, 2],
        systemActions: idle || status == PlaybackStatus.error
            ? const {}
            : const {MediaAction.seek},
        updatePosition: snapshot.position,
        bufferedPosition: snapshot.buffered,
        queueIndex: _currentIndex?.call(),
        errorMessage: snapshot.error,
      ),
    );

    final trackId = snapshot.trackId;
    if (trackId == null) {
      if (_lastTrackId != null) {
        _lastTrackId = null;
        mediaItem.add(null);
      }
    } else if (trackId != _lastTrackId) {
      _lastTrackId = trackId;
      mediaItem.add(_mediaItemFor(trackId));
    }
  }

  static AudioProcessingState _processingState(PlaybackStatus status) =>
      switch (status) {
        PlaybackStatus.idle => AudioProcessingState.idle,
        PlaybackStatus.loading => AudioProcessingState.loading,
        PlaybackStatus.playing ||
        PlaybackStatus.paused => AudioProcessingState.ready,
        PlaybackStatus.completed => AudioProcessingState.completed,
        PlaybackStatus.error => AudioProcessingState.error,
      };
}
