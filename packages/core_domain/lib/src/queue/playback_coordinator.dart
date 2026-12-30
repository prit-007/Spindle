import 'dart:async';

import '../contracts/audio_engine.dart';
import '../contracts/library_repository.dart';
import '../contracts/queue_repository.dart';
import '../models/lyrics.dart';
import '../models/playback.dart';
import '../models/queue.dart';
import '../models/sleep_timer.dart';
import '../models/track.dart';
import 'queue_controller.dart';

/// Fetch lyrics for a [track] from an online source.
///
/// Kept as a callback so [core_domain] stays pure: the concrete HTTP client
/// lives in the composition root.
typedef LyricsFetcher = Future<LyricsPayload?> Function(Track track);

/// Re-resolves an expired or HTTP-403/410 remote track stream before hot-swap.
typedef TrackStreamRefresher = Future<Track?> Function(Track track);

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
    LibraryRepository? libraryRepository,
    LyricsRepository? lyricsRepository,
    LyricsFetcher? lyricsFetcher,
    TrackStreamRefresher? trackRefresher,
    QueueController? queue,
    Duration persistInterval = const Duration(seconds: 5),
    void Function(String message)? onRecoveryWarning,
  }) : this._(
         engine,
         queueRepository,
         libraryRepository,
         lyricsRepository,
         queue ?? QueueController(),
         persistInterval,
         lyricsFetcher,
         trackRefresher,
         onRecoveryWarning,
       );

  PlaybackCoordinator._(
    this.engine,
    this.queueRepository,
    this.libraryRepository,
    this.lyricsRepository,
    this.queue,
    this._persistInterval,
    this.lyricsFetcher,
    this.trackRefresher,
    this.onRecoveryWarning,
  ) {
    _lastSnapshot = engine.currentState;
    _lastTrackId = _lastSnapshot.trackId;
    _engineSubscription = engine.stateStream.listen(_onEngineState);
    _queueSubscription = queue.changes.listen((_) {
      _dirty = true;
      unawaited(_flush());
    });
    _lyricsController = StreamController<LyricsPayload?>.broadcast();
  }

  /// Audio engine controlled by this coordinator.
  final AudioEngine engine;

  /// Queue checkpoint store.
  final QueueRepository queueRepository;

  /// Library store used to self-heal probed metadata (e.g. duration).
  final LibraryRepository? libraryRepository;

  /// Lyrics checkpoint store, when provided.
  final LyricsRepository? lyricsRepository;

  /// Online lyrics fetch callback, when provided.
  final LyricsFetcher? lyricsFetcher;

  /// Optional callback to refresh expired/403/410 remote stream URLs.
  final TrackStreamRefresher? trackRefresher;

  /// Optional sink for recovery warnings (e.g. track quarantines), so the
  /// app layer can route them into its structured logger. Pure Dart: no
  /// framework logging types cross this boundary.
  final void Function(String message)? onRecoveryWarning;

  /// Queue state machine exposed to the UI.
  final QueueController queue;

  // ignore: unused_field
  final Duration _persistInterval;
  late final StreamSubscription<PlaybackSnapshot> _engineSubscription;
  late final StreamSubscription<QueueSnapshot> _queueSubscription;
  late final StreamController<LyricsPayload?> _lyricsController;
  PlaybackSnapshot _lastSnapshot = const PlaybackSnapshot.idle();
  String? _lastTrackId;
  bool _dirty = false;
  bool _flushing = false;
  final Set<String> _recoveryAttemptedTrackIds = <String>{};
  final Set<String> _preResolvingTrackIds = <String>{};
  final Set<String> _durationHealedTrackIds = <String>{};
  bool _flushAgain = false;
  bool _disposed = false;
  final List<DateTime> _recentErrors = <DateTime>[];
  final Set<String> _quarantinedTrackIds = <String>{};
  bool _skipGuardTripped = false;

  /// Sleep timer plan — either timed (fires after a duration) or end-of-track
  /// (pauses on the next track transition).
  SleepTimerPlan? _sleepTimerPlan;
  Timer? _sleepTimer;
  String? _sleepTimerArmedTrackId;

  /// Emits the current volume factor (0.0-1.0) whenever the sleep timer fade
  /// changes it. Consumers (UI layer) apply this to their own volume control.
  final StreamController<double> _sleepTimerVolumeController =
      StreamController<double>.broadcast();

  /// Track IDs flagged after playback failures for user inspection.
  Set<String> get quarantinedTrackIds => Set.unmodifiable(_quarantinedTrackIds);

  /// True when 3+ consecutive playback errors occurred within 5 seconds.
  bool get skipGuardTripped => _skipGuardTripped;

  /// Clears the skip guard trip flag so playback can resume.
  void resetSkipGuard() {
    _recentErrors.clear();
    _skipGuardTripped = false;
  }

  /// Sleep timer plan, or null when no sleep timer is active.
  SleepTimerPlan? get sleepTimerPlan => _sleepTimerPlan;

  /// Wall-clock time remaining for a timed sleep timer; null for end-of-track
  /// plans or when no timer is active.
  Duration? get sleepTimerRemaining =>
      _sleepTimerPlan?.remaining(DateTime.now());

  /// Whether the active sleep timer is an end-of-track plan.
  bool get isSleepTimerEndOfTrack => _sleepTimerPlan?.isEndOfTrack ?? false;

  /// Whether the active timed sleep timer is currently in its fade window.
  bool get isSleepTimerFadingOut {
    final plan = _sleepTimerPlan;
    if (plan == null || plan.isEndOfTrack) return false;
    return plan.volumeFactor(DateTime.now()) < 1.0;
  }

  /// Stream of volume factor (0.0-1.0) updates for UI-driven volume fade.
  Stream<double> get sleepTimerVolumeStream =>
      _sleepTimerVolumeController.stream;

  /// Volume factor for [now] based on the active sleep timer plan.
  double sleepTimerVolumeFactor(DateTime now) {
    return _sleepTimerPlan?.volumeFactor(now) ?? 1.0;
  }

  /// Starts a timed sleep timer that fires after [duration] and applies a
  /// logarithmic volume taper across the final [fadeWindow].
  void startSleepTimer(
    Duration duration, {
    Duration fadeWindow = const Duration(seconds: 15),
  }) {
    cancelSleepTimer();
    _sleepTimerPlan = SleepTimerPlan.timed(
      DateTime.now(),
      duration,
      fadeWindow: fadeWindow,
    );
    _sleepTimerVolumeController.add(1.0);

    _sleepTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      final now = DateTime.now();
      final plan = _sleepTimerPlan;
      if (plan == null) return;
      if (plan.hasElapsed(now)) {
        cancelSleepTimer();
        unawaited(engine.pause());
        return;
      }
      final factor = plan.volumeFactor(now);
      _sleepTimerVolumeController.add(factor);
    });
  }

  /// Arms an end-of-track sleep timer that pauses on the next track
  /// transition (detected via [PlaybackStatus.completed]).
  void startEndOfTrackSleepTimer() {
    cancelSleepTimer();
    _sleepTimerPlan = SleepTimerPlan.endOfTrack();
    _sleepTimerArmedTrackId = engine.currentState.trackId;
  }

  /// Cancels the active sleep timer and restores any fade state.
  void cancelSleepTimer() {
    _sleepTimer?.cancel();
    _sleepTimer = null;
    _sleepTimerPlan = null;
    _sleepTimerArmedTrackId = null;
    _sleepTimerVolumeController.add(1.0);
  }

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

    final resolvable = <Track>[];
    var adjustedIndex = 0;
    for (var i = 0; i < checkpoint.tracks.length; i++) {
      final track = checkpoint.tracks[i];
      if (track.uri == null) continue;
      if (i <= checkpoint.activeIndex) {
        adjustedIndex = resolvable.length;
      }
      resolvable.add(track);
    }
    if (resolvable.isEmpty) {
      return false;
    }
    final safeIndex = adjustedIndex.clamp(0, resolvable.length - 1);

    queue.restore(
      resolvable,
      startIndex: safeIndex,
      repeatMode: checkpoint.repeatMode,
      shuffle: checkpoint.shuffleEnabled,
    );
    await engine.loadQueue(
      _items(resolvable),
      initialIndex: safeIndex,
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
    await _resolveAndLoadQueueAt(index, updateCursor: true);
  }

  /// Advances the queue and plays the next entry.
  Future<void> next() async {
    if (queue.advance(automatic: false) == null) {
      return;
    }
    await _resolveAndLoadQueueAt(queue.snapshot.currentIndex);
  }

  /// Moves to the previous queue entry and plays it.
  Future<void> previous() async {
    if (queue.previous() == null) {
      return;
    }
    await _resolveAndLoadQueueAt(queue.snapshot.currentIndex);
  }

  Future<void> _resolveAndLoadQueueAt(
    int index, {
    bool updateCursor = false,
  }) async {
    var tracks = queue.snapshot.tracks;
    if (index < 0 || index >= tracks.length) {
      return;
    }
    var target = tracks[index];
    if (target.uri == null && trackRefresher != null) {
      try {
        final refreshed = await trackRefresher!(target);
        if (refreshed != null && refreshed.uri != null) {
          final updated = List<Track>.of(tracks);
          updated[index] = refreshed;
          queue.setQueue(updated, startIndex: index);
          tracks = queue.snapshot.tracks;
          target = tracks[index];
        }
      } on Object catch (error) {
        onRecoveryWarning?.call('Could not resolve "${target.title}": $error');
        for (var nextIdx = index + 1; nextIdx < tracks.length; nextIdx++) {
          final candidate = tracks[nextIdx];
          if (candidate.uri != null) {
            await _resolveAndLoadQueueAt(nextIdx, updateCursor: true);
            return;
          }
        }
        await engine.stop();
        rethrow;
      }
    }
    if (target.uri == null) {
      await engine.stop();
      throw StateError('Track ${target.id} has no resolvable URI.');
    }
    if (updateCursor && queue.snapshot.currentIndex != index) {
      queue.playAt(index);
    }
    final resolvableTracks = <Track>[];
    var mappedIndex = 0;
    for (var i = 0; i < tracks.length; i++) {
      final t = tracks[i];
      if (t.uri == null) continue;
      if (i == index) {
        mappedIndex = resolvableTracks.length;
      }
      resolvableTracks.add(t);
    }
    await engine.loadQueue(_items(resolvableTracks), initialIndex: mappedIndex);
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

  /// Seeks within the active track and persists the updated checkpoint.
  Future<void> seek(Duration position) async {
    await engine.seek(position);
    _lastSnapshot = _lastSnapshot.copyWith(position: position);
    _dirty = true;
    unawaited(_flush());
  }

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

  /// Persists and emits manually-fetched [lyrics] for [track] without running
  /// the automatic waterfall again.
  Future<void> applyLyricsOverride(Track track, LyricsPayload lyrics) async {
    if (lyricsRepository != null) {
      await lyricsRepository!.write(track, lyrics);
    }
    if (_lastTrackId == track.id) {
      _currentLyrics = lyrics;
      if (!_lyricsController.isClosed) {
        _lyricsController.add(lyrics);
      }
    }
  }

  /// Stops persistence and releases coordinator subscriptions.
  Future<void> dispose({bool disposeEngine = false}) async {
    if (_disposed) {
      return;
    }
    _disposed = true;
    _sleepTimer?.cancel();
    await _engineSubscription.cancel();
    await _queueSubscription.cancel();
    await _sleepTimerVolumeController.close();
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
      final index = queue.snapshot.tracks.indexWhere((t) => t.id == trackId);
      if (index >= 0 && index != queue.snapshot.currentIndex) {
        queue.playAt(index);
      }
      _dirty = true;
      unawaited(_flush());
      unawaited(_loadLyrics(_trackFor(trackId)));
      if (_sleepTimerPlan?.isEndOfTrack == true &&
          _sleepTimerArmedTrackId != null &&
          trackId != _sleepTimerArmedTrackId) {
        cancelSleepTimer();
        unawaited(engine.pause());
      }
    }

    _maybeSelfHealDuration(snapshot);

    switch (snapshot.status) {
      case PlaybackStatus.playing:
        _recentErrors.clear();
        _skipGuardTripped = false;
        if (snapshot.trackId != null) {
          _recoveryAttemptedTrackIds.remove(snapshot.trackId);
        }
        _dirty = true;
        _maybePreResolveNextTrack(snapshot);
      case PlaybackStatus.loading:
        _dirty = true;
      case PlaybackStatus.paused:
        _dirty = true;
        unawaited(_flush());
      case PlaybackStatus.completed:
        _dirty = true;
        unawaited(_flush());
        if (_sleepTimerPlan?.isEndOfTrack == true) {
          cancelSleepTimer();
          unawaited(engine.pause());
          break;
        }
        unawaited(_handleCompletedAutoAdvance());
      case PlaybackStatus.error:
        final failedTrack = _trackFor(snapshot.trackId);
        if (failedTrack != null &&
            trackRefresher != null &&
            !_recoveryAttemptedTrackIds.contains(failedTrack.id) &&
            (failedTrack.uri?.scheme == 'http' ||
                failedTrack.uri?.scheme == 'https')) {
          _recoveryAttemptedTrackIds.add(failedTrack.id);
          unawaited(_recoverExpiredTrack(failedTrack, snapshot.position));
          return;
        }
        final now = DateTime.now().toUtc();
        _recentErrors
          ..add(now)
          ..removeWhere((t) => now.difference(t) > const Duration(seconds: 5));
        if (snapshot.trackId != null) {
          _quarantinedTrackIds.add(snapshot.trackId!);
        }
        if (_recentErrors.length >= 3) {
          _skipGuardTripped = true;
        }
        _dirty = true;
        unawaited(_flush());
      case PlaybackStatus.idle:
        break;
    }
  }

  Future<void> _recoverExpiredTrack(
    Track failedTrack,
    Duration resumePosition,
  ) async {
    try {
      final refreshed = await trackRefresher!(failedTrack);
      if (_disposed || refreshed == null || refreshed.uri == null) return;
      final tracks = List<Track>.from(queue.snapshot.tracks);
      final idx = tracks.indexWhere((t) => t.id == failedTrack.id);
      if (idx < 0) return;
      tracks[idx] = refreshed;
      queue.restore(
        tracks,
        startIndex: idx,
        shuffle: queue.snapshot.shuffleEnabled,
        repeatMode: queue.snapshot.repeatMode,
      );
      await engine.loadQueue(
        _items(tracks),
        initialIndex: idx,
        startAt: resumePosition,
      );
      await engine.play();
    } catch (error) {
      onRecoveryWarning?.call(
        'Queue recovery: quarantining track "${failedTrack.id}" '
        '(${failedTrack.title}) after failure: $error',
      );
      _quarantinedTrackIds.add(failedTrack.id);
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

  void _maybePreResolveNextTrack(PlaybackSnapshot snapshot) {
    final refresher = trackRefresher;
    if (_disposed || refresher == null) return;
    if (snapshot.duration <= Duration.zero) return;
    final remaining = snapshot.duration - snapshot.position;
    if (remaining > const Duration(seconds: 18)) return;

    final snap = queue.snapshot;
    final nextIdx = snap.currentIndex + 1;
    if (nextIdx < 0 || nextIdx >= snap.tracks.length) return;
    final nextTrack = snap.tracks[nextIdx];
    if (nextTrack.uri != null || _preResolvingTrackIds.contains(nextTrack.id)) {
      return;
    }
    _preResolvingTrackIds.add(nextTrack.id);
    unawaited(
      refresher(nextTrack)
          .then((refreshed) {
            if (_disposed || refreshed == null || refreshed.uri == null) return;
            final latestSnap = queue.snapshot;
            if (nextIdx >= latestSnap.tracks.length ||
                latestSnap.tracks[nextIdx].id != nextTrack.id) {
              return;
            }
            final updated = List<Track>.of(latestSnap.tracks);
            updated[nextIdx] = refreshed;
            queue.restore(
              updated,
              startIndex: latestSnap.currentIndex,
              shuffle: latestSnap.shuffleEnabled,
              repeatMode: latestSnap.repeatMode,
            );
            final resolvedUri = refreshed.uri;
            if (resolvedUri != null) {
              unawaited(
                engine.prepareNextSource(
                  AudioSourceItem(
                    trackId: refreshed.id,
                    uri: resolvedUri,
                    isRemote: refreshed.sourceId != 'local',
                    headers: refreshed.streamHeaders,
                  ),
                ),
              );
            }
          })
          .catchError((Object _) {
            // Best-effort pre-resolution; playback-time resolution handles errors.
          }),
    );
  }

  void _maybeSelfHealDuration(PlaybackSnapshot snapshot) {
    final trackId = snapshot.trackId;
    final duration = snapshot.duration;
    if (trackId == null || duration <= Duration.zero) {
      return;
    }
    if (_durationHealedTrackIds.contains(trackId)) {
      return;
    }
    final track = _trackFor(trackId);
    if (track == null || track.duration > Duration.zero) {
      return;
    }
    _durationHealedTrackIds.add(trackId);
    final tracks = List<Track>.from(queue.snapshot.tracks);
    final idx = tracks.indexWhere((t) => t.id == trackId);
    if (idx >= 0) {
      tracks[idx] = track.copyWith(duration: duration);
      queue.restore(
        tracks,
        startIndex: queue.snapshot.currentIndex,
        shuffle: queue.snapshot.shuffleEnabled,
        repeatMode: queue.snapshot.repeatMode,
      );
    }
    final repo = libraryRepository;
    if (repo != null) {
      unawaited(repo.updateTrackDuration(trackId, duration));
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
          headers: track.streamHeaders,
        ),
  ];

  Track? _trackFor(String? id) {
    if (id == null) {
      return null;
    }
    final index = queue.snapshot.tracks.indexWhere((t) => t.id == id);
    return index >= 0 ? queue.snapshot.tracks[index] : null;
  }

  Future<void> _handleCompletedAutoAdvance() async {
    if (_disposed) {
      return;
    }
    final advanced = queue.advance(automatic: true);
    if (advanced == null) {
      return;
    }
    try {
      await _resolveAndLoadQueueAt(queue.snapshot.currentIndex);
    } catch (_) {
      // Keep checkpoint state consistent even if load/play fails.
      _dirty = true;
      unawaited(_flush());
    }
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
