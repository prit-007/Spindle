import 'dart:async';

import '../contracts/audio_engine.dart';
import '../contracts/library_repository.dart';
import '../contracts/queue_repository.dart';
import '../models/lyrics.dart';
import '../models/playback.dart';
import '../models/queue.dart';
import '../models/track.dart';
import 'queue_controller.dart';

/// Fetch lyrics for a [track] from an online source.
///
/// Kept as a callback so [core_domain] stays pure: the concrete HTTP client
/// lives in the composition root.
typedef LyricsFetcher = Future<LyricsPayload?> Function(Track track);

/// Binds the queue state machine, audio engine, and crash-safe checkpoint.
///
/// The coordinator is the only place that turns domain tracks into engine
/// sources and the only writer of queue checkpoints. Widgets observe
/// [queue] and [engine] instead of keeping parallel track lists.
final class PlaybackCoordinator {
  /// Creates a coordinator.
  PlaybackCoordinator({
    required AudioEngine engine,
    required QueueRepository queueRepository,
    LyricsRepository? lyricsRepository,
    LyricsFetcher? lyricsFetcher,
    QueueController? queue,
    Duration persistInterval = const Duration(seconds: 5),
  }) : this._(
         engine,
         queueRepository,
         lyricsRepository,
         queue ?? QueueController(),
         persistInterval,
         lyricsFetcher,
       );

  PlaybackCoordinator._(
    this.engine,
    this.queueRepository,
    this.lyricsRepository,
    this.queue,
    this._persistInterval,
    this.lyricsFetcher,
  ) {
    _lastSnapshot = engine.currentState;
    _lastTrackId = _lastSnapshot.trackId;
    _engineSubscription = engine.stateStream.listen(_onEngineState);
    _queueSubscription = queue.changes.listen((_) => _dirty = true);
    _timer = Timer.periodic(_persistInterval, (_) => _flushIfDirty());
    _lyricsController = StreamController<LyricsPayload?>.broadcast();
  }

  /// Audio engine controlled by this coordinator.
  final AudioEngine engine;

  /// Queue checkpoint store.
  final QueueRepository queueRepository;

  /// Lyrics checkpoint store, when provided.
  final LyricsRepository? lyricsRepository;

  /// Online lyrics fetch callback, when provided.
  final LyricsFetcher? lyricsFetcher;

  /// Queue state machine exposed to the UI.
  final QueueController queue;

  final Duration _persistInterval;
  late final StreamSubscription<PlaybackSnapshot> _engineSubscription;
  late final StreamSubscription<QueueSnapshot> _queueSubscription;
  late final Timer _timer;
  late final StreamController<LyricsPayload?> _lyricsController;
  PlaybackSnapshot _lastSnapshot = const PlaybackSnapshot.idle();
  String? _lastTrackId;
  bool _dirty = false;
  bool _flushing = false;
  bool _flushAgain = false;
  bool _disposed = false;

  /// Latest engine state, including the position used by checkpoints.
  PlaybackSnapshot get currentState => _lastSnapshot;

  /// Latest lyrics for the current track, when available.
  Stream<LyricsPayload?> get lyrics => _lyricsController.stream;

  /// Current lyrics payload, synchronously.
  LyricsPayload? get currentLyrics => _currentLyrics;
  LyricsPayload? _currentLyrics;

  /// Whether lyrics are currently being fetched from the online source.
  Stream<bool> get lyricsIsLoadingStream => _lyricsIsLoadingController.stream;
  final StreamController<bool> _lyricsIsLoadingController =
      StreamController<bool>.broadcast();

  void _setLyricsLoading(bool value) {
    if (!_lyricsIsLoadingController.isClosed) {
      _lyricsIsLoadingController.add(value);
    }
  }

  /// Restores the last checkpoint and parks playback at the saved position.
  ///
  /// Returns false when there is no checkpoint to restore. Never autoplays.
  Future<bool> restore() async {
    final checkpoint = await queueRepository.read();
    if (checkpoint == null || checkpoint.tracks.isEmpty) {
      return false;
    }

    queue.restore(
      checkpoint.tracks,
      startIndex: checkpoint.activeIndex,
      repeatMode: checkpoint.repeatMode,
      shuffle: checkpoint.shuffleEnabled,
    );
    await engine.loadQueue(
      _items(checkpoint.tracks),
      initialIndex: checkpoint.activeIndex,
      startAt: checkpoint.position,
    );
    _lastSnapshot = engine.currentState;
    _lastTrackId = _lastSnapshot.trackId;
    return true;
  }

  /// Loads and plays the queue entry at [index].
  Future<void> playAt(int index) async {
    final snapshot = queue.snapshot;
    if (index < 0 || index >= snapshot.tracks.length) {
      return;
    }
    final items = _items(snapshot.tracks);
    queue.playAt(index);
    await engine.loadQueue(items, initialIndex: index);
    await engine.play();
  }

  /// Advances the queue and plays the next entry.
  Future<void> next() async {
    if (queue.advance(automatic: false) == null) {
      return;
    }
    final snapshot = queue.snapshot;
    await engine.loadQueue(
      _items(snapshot.tracks),
      initialIndex: snapshot.currentIndex,
    );
    await engine.play();
  }

  /// Moves to the previous queue entry and plays it.
  Future<void> previous() async {
    if (queue.previous() == null) {
      return;
    }
    final snapshot = queue.snapshot;
    await engine.loadQueue(
      _items(snapshot.tracks),
      initialIndex: snapshot.currentIndex,
    );
    await engine.play();
  }

  /// Toggles transport, loading the current queue entry first when idle.
  Future<void> togglePlayPause() async {
    if (engine.currentState.isPlaying) {
      await engine.pause();
      return;
    }
    if (engine.currentState.status == PlaybackStatus.idle &&
        queue.snapshot.tracks.isNotEmpty) {
      await playAt(queue.snapshot.currentIndex);
      return;
    }
    await engine.play();
  }

  /// Seeks within the active track.
  Future<void> seek(Duration position) => engine.seek(position);

  /// Applies a DSP profile to the active audio engine.
  Future<void> setDspProfile(DspProfile profile) => engine.setDspChain(profile);

  /// Selects an audio output device on the active engine (`null` = auto).
  Future<void> setAudioOutputDevice(String? deviceId) =>
      engine.setAudioOutputDevice(deviceId);

  /// Writes the checkpoint now, bypassing the throttle window.
  Future<void> flush() => _flush();

  /// Re-fetches lyrics for the current track from the online source.
  Future<void> refreshLyrics() async {
    final track = _trackFor(_lastTrackId);
    if (track == null || lyricsFetcher == null || lyricsRepository == null) {
      return;
    }
    _lyricsIsLoadingController.add(true);
    if (!_lyricsController.isClosed) {
      _lyricsController.add(null);
    }
    _setLyricsLoading(true);
    try {
      final lyrics = await lyricsFetcher!(track);
      if (lyrics != null) {
        await lyricsRepository!.write(track, lyrics);
        _currentLyrics = lyrics;
        if (!_lyricsController.isClosed) {
          _lyricsController.add(lyrics);
        }
      }
    } finally {
      _setLyricsLoading(false);
    }
  }

  /// Stops persistence and releases coordinator subscriptions.
  Future<void> dispose({bool disposeEngine = false}) async {
    if (_disposed) {
      return;
    }
    _disposed = true;
    _timer.cancel();
    await _engineSubscription.cancel();
    await _queueSubscription.cancel();
    await _lyricsController.close();
    await _lyricsIsLoadingController.close();
    await _flush(force: true);
    await queue.close();
    if (disposeEngine) {
      await engine.dispose();
    }
  }

  void _onEngineState(PlaybackSnapshot snapshot) {
    _lastSnapshot = snapshot;
    final trackId = snapshot.trackId;
    if (trackId != null && trackId != _lastTrackId) {
      _lastTrackId = trackId;
      unawaited(_loadLyrics(_trackFor(trackId)));
      final index = queue.snapshot.tracks.indexWhere((t) => t.id == trackId);
      if (index >= 0 && index != queue.snapshot.currentIndex) {
        queue.playAt(index);
      }
    }

    switch (snapshot.status) {
      case PlaybackStatus.playing:
      case PlaybackStatus.loading:
        _dirty = true;
      case PlaybackStatus.paused:
      case PlaybackStatus.completed:
      case PlaybackStatus.error:
        _dirty = true;
        unawaited(_flush());
      case PlaybackStatus.idle:
        break;
    }
  }

  void _flushIfDirty() {
    if (_dirty) {
      unawaited(_flush());
    }
  }

  Future<void> _flush({bool force = false}) async {
    if (_disposed && !force) {
      return;
    }
    if (_flushing) {
      _flushAgain = true;
      return;
    }
    _flushing = true;
    try {
      do {
        _flushAgain = false;
        _dirty = false;
        await _writeCheckpoint();
      } while (_dirty || _flushAgain);
    } finally {
      _flushing = false;
    }
  }

  Future<void> _writeCheckpoint() async {
    final snapshot = queue.snapshot;
    if (snapshot.tracks.isEmpty) {
      await queueRepository.clear();
      return;
    }
    await queueRepository.write(
      PersistedQueue(
        tracks: snapshot.tracks,
        activeIndex: snapshot.currentIndex,
        position: _lastSnapshot.position,
        shuffleEnabled: snapshot.shuffleEnabled,
        repeatMode: snapshot.repeatMode,
      ),
    );
  }

  List<AudioSourceItem> _items(List<Track> tracks) => [
    for (final track in tracks)
      if (track.uri == null)
        throw StateError('Track ${track.id} has no resolvable URI.')
      else
        AudioSourceItem(
          trackId: track.id,
          uri: track.uri!,
          isRemote: track.uri!.scheme == 'http' || track.uri!.scheme == 'https',
        ),
  ];

  Track? _trackFor(String? id) {
    if (id == null) {
      return null;
    }
    final index = queue.snapshot.tracks.indexWhere((t) => t.id == id);
    return index >= 0 ? queue.snapshot.tracks[index] : null;
  }

  Future<void> _loadLyrics(Track? track) async {
    _lyricsIsLoadingController.add(true);
    if (!_lyricsController.isClosed) {
      _lyricsController.add(null);
    }
    if (track == null || lyricsRepository == null) {
      _currentLyrics = null;
      if (!_lyricsController.isClosed) {
        _lyricsController.add(null);
      }
      _lyricsIsLoadingController.add(false);
      return;
    }
    LyricsPayload? lyrics = await lyricsRepository!.read(track);
    if (lyrics == null && lyricsFetcher != null) {
      lyrics = await lyricsFetcher!(track);
      if (lyrics != null) {
        await lyricsRepository!.write(track, lyrics);
      } else {
        await lyricsRepository!.writeMiss(track, at: DateTime.now().toUtc());
      }
    }
    _currentLyrics = lyrics;
    if (!_lyricsController.isClosed) {
      _lyricsController.add(lyrics);
    }
    _lyricsIsLoadingController.add(false);
  }
}
