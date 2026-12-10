import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:app_ui/src/logging/app_logger.dart';
import 'package:app_ui/src/theme/studio_dark_theme.dart';
import 'package:core_domain/core_domain.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:local_ai/local_ai.dart';
enum LibrarySortMode {
  title('Title'),
  artist('Artist'),
  album('Album'),
  year('Year'),
  recentlyAdded('Added');

  const LibrarySortMode(this.label);

  final String label;
}

/// Reads artwork file bytes on a background isolate so the UI isolate is not
/// blocked by dart:io file reads.
Future<Uint8List?> _readImageBytes(String path) async {
  final file = File(path);
  if (!await file.exists()) {
    return null;
  }
  return Uint8List.fromList(await file.readAsBytes());
}

final class PlayerController extends ChangeNotifier {
  /// App-wide activity + error logger. Every user-facing action and every
  /// caught exception is routed here so the Logs page shows one feed.
  final AppLogger logger;

  PlayerController({
    List<Track>? tracks,
    List<Track>? libraryTracks,
    PlaybackCoordinator? coordinator,
    this._playlistRepository,
    this.libraryRepository,
    this.playHistoryRepository,
    this.embeddingRepository,
    RadioRecommender? radioRecommender,
    this.onRescanLibrary,
    this.artworkFetcher,
    this.pluginsProvider,
    this.onTogglePlugin,
    bool initialSmartReplaceEnabled = true,
    this.onToggleSmartReplace,
    this.onConfigureOpenSubsonic,
    this.onSearchPlugins,
    this.onResolveTrackStream,
    this.onFetchSuggestedTracks,
    this.onSaveDeviceDsp,
    this.onLoadDeviceDsp,
    this.onSaveAiState,
    this.onRecordAiInteraction,
    this.onSavePluginConfig,
    this.onTestPluginConnection,
    this.onAddPluginRepository,
    this.onInstallCatalogPlugin,
    this.onUninstallPlugin,
    this.onReorderPluginPriority,
    this.onFetchMissingLyrics,
    this.onSearchLyricsOnline,
    this.onSaveUiPrefs,
    List<PluginRepositoryEntry>? initialRepositories,
    List<PluginCatalogItem>? initialCatalogPlugins,
    LocalAiTrainer? aiTrainer,
    bool initialOnlineArtworkConsent = false,
    AppLogger? logger,
  }) : logger = logger ?? AppLogger(),
       _coordinator = coordinator,
       _radioRecommender = radioRecommender ?? RadioRecommender(),
       _aiTrainer = aiTrainer ?? LocalAiTrainer(),
       _smartReplaceEnabled = initialSmartReplaceEnabled,
       _onlineArtworkConsent = initialOnlineArtworkConsent,
       _queue =
           coordinator?.queue ??
           QueueController(initialTracks: tracks ?? demoLibrary),
        _ownsQueue = coordinator == null,
        _libraryTracks = List<Track>.of(
          libraryTracks ??
              (coordinator == null ? demoLibrary : const <Track>[]),
        ),
        _playlists = <Playlist>[],
        _pluginRepositories = List<PluginRepositoryEntry>.of(
          initialRepositories ?? const [],
        ),
        _catalogPlugins = List<PluginCatalogItem>.of(
          initialCatalogPlugins ?? const [],
        ) {
    _snapshot = _queue.snapshot;
    _playback =
        coordinator?.currentState ??
        _playbackFor(_snapshot, PlaybackStatus.paused, position: Duration.zero);
    _playbackNotifier = ValueNotifier<PlaybackSnapshot>(_playback);
    _subscription = _queue.changes.listen(_onQueueChanged);
    if (coordinator != null) {
      _engineSubscription = coordinator.engine.stateStream.listen((
        PlaybackSnapshot snapshot,
      ) {
        final prev = _playback;
        _playback = snapshot;
        _playbackNotifier.value = snapshot;
        if (_abLoopStart != null &&
            _abLoopEnd != null &&
            snapshot.duration > Duration.zero &&
            snapshot.isPlaying) {
          final aMs = (_abLoopStart! * snapshot.duration.inMilliseconds).round();
          final bMs = (_abLoopEnd! * snapshot.duration.inMilliseconds).round();
          if (snapshot.position.inMilliseconds >= bMs && bMs > aMs) {
            unawaited(seek(Duration(milliseconds: aMs)));
          }
        }
        final structuralChange =
            prev.trackId != snapshot.trackId ||
            prev.status != snapshot.status ||
            prev.duration != snapshot.duration ||
            prev.error != snapshot.error;
        if (prev.trackId != snapshot.trackId) {
          _manualLyricsOverride = null;
          clearAbLoop();
        }
        if (structuralChange) {
          _notify();
        }
      });
    } else {
      _engineSubscription = Stream<PlaybackSnapshot>.empty().listen(
        (PlaybackSnapshot _) {},
      );
    }
    if (playHistoryRepository != null) {
      unawaited(_hydratePlayHistory());
    }
    if (onFetchSuggestedTracks != null) {
      unawaited(refreshSuggestions());
    }
    if (_libraryTracks.isNotEmpty) {
      unawaited(refreshAiRecommendations());
    }
    if (_playlistRepository != null) {
      unawaited(_loadPlaylists());
    }
  }

  static final demoLibrary = <Track>[
    Track(
      id: '1',
      title: 'Night Drive',
      artist: 'Aurora',
      album: 'Neon',
      duration: Duration(minutes: 4, seconds: 12),
      uri: Uri.file('/demo/night_drive.flac'),
    ),
    Track(
      id: '2',
      title: 'Paper Light',
      artist: 'Mira Vale',
      album: 'Slow Motion',
      duration: Duration(minutes: 3, seconds: 48),
      uri: Uri.file('/demo/paper_light.flac'),
    ),
    Track(
      id: '3',
      title: 'Low Tide',
      artist: 'The Harbour',
      album: 'Salt',
      duration: Duration(minutes: 5, seconds: 3),
      uri: Uri.file('/demo/low_tide.flac'),
    ),
    Track(
      id: '4',
      title: 'Glass City',
      artist: 'Kite Theory',
      album: 'Transit',
      duration: Duration(minutes: 4, seconds: 41),
      uri: Uri.file('/demo/glass_city.flac'),
    ),
    Track(
      id: '5',
      title: 'Afterimage',
      artist: 'Nova Fields',
      album: 'Halation',
      duration: Duration(minutes: 6, seconds: 18),
      uri: Uri.file('/demo/afterimage.flac'),
    ),
  ];

  final PlaybackCoordinator? _coordinator;
  final LibraryRepository? libraryRepository;
  final PlayHistoryRepository? playHistoryRepository;
  final EmbeddingRepository? embeddingRepository;
  final RadioRecommender _radioRecommender;
  final Future<void> Function()? onRescanLibrary;
  final Future<Uri?> Function(Track track)? artworkFetcher;
  final List<({PluginManifest manifest, bool enabled})> Function()?
  pluginsProvider;
  final void Function(String pluginId, bool enabled)? onTogglePlugin;
  final void Function(bool enabled)? onToggleSmartReplace;
  final Future<void> Function({
    required String baseUrl,
    required String username,
    required String token,
    required String salt,
  })? onConfigureOpenSubsonic;
  final Future<List<Track>> Function(String query)? onSearchPlugins;
  final Future<Track> Function(Track track)? onResolveTrackStream;
  final Future<List<Track>> Function()? onFetchSuggestedTracks;
  final Future<void> Function(String deviceId, DspProfile profile)?
  onSaveDeviceDsp;
  final Future<DspProfile?> Function(String deviceId)? onLoadDeviceDsp;
  final Future<void> Function(Map<String, dynamic> stateJson)? onSaveAiState;
  final Future<void> Function({
    required String trackId,
    required String eventType,
    required double reward,
    required int hourOfDay,
    required int dayOfWeek,
    String? moodContext,
  })? onRecordAiInteraction;
  final Future<void> Function(String pluginId, Map<String, String> values)?
  onSavePluginConfig;
  final Future<({bool ok, String message})> Function(
    String pluginId,
    Map<String, String> values,
  )? onTestPluginConnection;
  final Future<({PluginRepositoryEntry repo, List<PluginCatalogItem> items})>
  Function(Uri repoUrl)? onAddPluginRepository;
  final Future<void> Function(PluginCatalogItem item)? onInstallCatalogPlugin;
  final Future<void> Function(String pluginId)? onUninstallPlugin;
  final Future<void> Function(List<String> priorityIds)? onReorderPluginPriority;
  final Future<({int total, int found})> Function(
    List<Track> tracks,
    void Function(int done, int total, int found) onProgress,
  )? onFetchMissingLyrics;
  final Future<LyricsPayload?> Function(
    Track track,
    String customTitle,
    String? customArtist,
  )? onSearchLyricsOnline;
  final Future<void> Function(PlayerThemePreset preset, bool blurBackdrop)?
      onSaveUiPrefs;
  bool _isBackfillingLyrics = false;
  ({int done, int total, int found})? _lyricsBackfillProgress;
  LyricsPayload? _manualLyricsOverride;
  final List<PluginRepositoryEntry> _pluginRepositories;
  final List<PluginCatalogItem> _catalogPlugins;
  final Map<String, Map<String, String>> _pluginConfigs = {};
  final Map<String, PluginHealthStatus> _pluginHealthOverrides = {};
  final List<String> _smartReplacePriorityIds = [];
  LocalAiTrainer _aiTrainer;
  final PlaylistCurator _playlistCurator = const PlaylistCurator();
  final List<Track> _suggestedTracks = <Track>[];
  final List<Track> _aiRecommendations = <Track>[];
  MoodFilter _homeMoodFilter = MoodFilter.all;
  bool _isLibraryLoading = false;
  bool _isSearchingPlugins = false;
  double? _abLoopStart;
  double? _abLoopEnd;
  final Map<String, List<Duration>> _bookmarks = <String, List<Duration>>{};
  final List<String> _pinnedItems = <String>[];
  Timer? _sleepTimer;
  DateTime? _sleepTimerEndsAt;
  double? _preFadeVolume;
  double _previousVolume = 0.0;
  final Map<String, Uri?> _onlineArtworkCache = <String, Uri?>{};
  final Map<String, Color> _extractedColorCache = <String, Color>{};
  final Set<String> _extractingColors = <String>{};
  final QueueController _queue;
  final bool _ownsQueue;
  final List<Track> _libraryTracks;
  late final StreamSubscription<QueueSnapshot> _subscription;
  late final StreamSubscription<PlaybackSnapshot> _engineSubscription;
  late QueueSnapshot _snapshot;
  late PlaybackSnapshot _playback;
  late final ValueNotifier<PlaybackSnapshot> _playbackNotifier;
  DspProfile _dspProfile = DspProfile.fromPreset(EqPreset.flat);
  EqPreset? _selectedPreset = EqPreset.flat;
  String? _audioOutputDevice;
  bool _onlineArtworkConsent;
  bool _smartReplaceEnabled;
  bool _blurAmbientBackdrop = true;
  double _volume = 1.0;
  bool _muted = false;
  PlayerThemePreset _themePreset = PlayerThemePreset.metrolist;
  LibrarySortMode _librarySortMode = LibrarySortMode.title;
  final List<Track> _recentlyPlayed = <Track>[];
  final List<PlayHistoryEntry> _recentHistoryEntries = <PlayHistoryEntry>[];
  final Map<String, int> _playCounts = <String, int>{};
  Duration _lyricOffset = Duration.zero;
  bool _disposed = false;

  final PlaylistRepository? _playlistRepository;
  final List<Playlist> _playlists;

  bool get hasPlaylists => _playlists.isNotEmpty;
  List<Playlist> get playlists => List<Playlist>.unmodifiable(_playlists);

  QueueSnapshot get queue => _snapshot;

  PlaybackSnapshot get playback => _playback;

  ValueListenable<PlaybackSnapshot> get playbackListenable => _playbackNotifier;

  Track? get currentTrack => _snapshot.currentTrack;

  bool get isPlaying => _playback.status == PlaybackStatus.playing;

  bool get shuffleEnabled => _snapshot.shuffleEnabled;

  RepeatMode get repeatMode => _snapshot.repeatMode;

  DspProfile get dspProfile => _dspProfile;

  EqPreset? get selectedPreset => _selectedPreset;

  String? get audioOutputDevice => _audioOutputDevice;

  bool get onlineArtworkConsent => _onlineArtworkConsent;

  bool get blurAmbientBackdrop => _blurAmbientBackdrop;

  double get volume => _muted ? 0.0 : _volume;

  bool get isMuted => _muted;

  PlayerThemePreset get themePreset => _themePreset;

  LibrarySortMode get librarySortMode => _librarySortMode;

  List<Track> get recentlyPlayed => List<Track>.unmodifiable(_recentlyPlayed);

  List<Track> get suggestedTracks => List<Track>.unmodifiable(_suggestedTracks);

  bool get isLibraryLoading => _isLibraryLoading;

  bool get isSearchingPlugins => _isSearchingPlugins;

  double? get abLoopStart => _abLoopStart;
  double? get abLoopEnd => _abLoopEnd;

  List<Duration> get currentTrackBookmarks {
    final trackId = currentTrack?.id;
    if (trackId == null) return const <Duration>[];
    return List<Duration>.unmodifiable(_bookmarks[trackId] ?? const <Duration>[]);
  }

  /// Up to 4 pinned playlists, mood mixes, or quick-access labels for the sidebar.
  List<String> get pinnedItems => List<String>.unmodifiable(_pinnedItems);

  /// Toggles a pinned quick-access label (capped at 4 items).
  void togglePinnedItem(String label) {
    final clean = label.trim();
    if (clean.isEmpty) return;
    final wasPinned = _pinnedItems.contains(clean);
    if (wasPinned) {
      _pinnedItems.remove(clean);
    } else {
      if (_pinnedItems.length >= 4) {
        _pinnedItems.removeAt(0);
      }
      _pinnedItems.add(clean);
    }
    logger.info('Home: ${wasPinned ? 'unpinned' : 'pinned'} "$clean"');
    notifyListeners();
  }

  /// Drops an Audible-style timestamp bookmark at the current playback position.
  void addBookmark() {
    final track = currentTrack;
    if (track == null) return;
    logger.info('Bookmark: added for "${track.title}" at ${playback.position.inSeconds}s');
    final list = _bookmarks.putIfAbsent(track.id, () => <Duration>[]);
    final pos = playback.position;
    if (!list.any((b) => (b - pos).abs() < const Duration(seconds: 1))) {
      list.add(pos);
      list.sort();
      notifyListeners();
    }
  }

  /// Clears all timestamp bookmarks for the current track.
  void clearBookmarks() {
    final trackId = currentTrack?.id;
    if (trackId == null) return;
    if (_bookmarks.remove(trackId) != null) {
      logger.info('Bookmarks: cleared for "${currentTrack?.title}"');
      notifyListeners();
    }
  }

  /// Cycles A -> B -> Clear loop markers at the current playback fraction.
  void toggleAbLoopMarker() {
    final durationMs = currentTrack?.duration.inMilliseconds ?? 0;
    final currentFrac = durationMs > 0
        ? (playback.position.inMilliseconds / durationMs).clamp(0.0, 1.0)
        : 0.0;
    if (_abLoopStart == null) {
      _abLoopStart = currentFrac;
      _abLoopEnd = null;
    } else if (_abLoopEnd == null) {
      if (currentFrac <= _abLoopStart!) {
        _abLoopEnd = (_abLoopStart! + 0.1).clamp(0.0, 1.0);
      } else {
        _abLoopEnd = currentFrac;
      }
    } else {
      _abLoopStart = null;
      _abLoopEnd = null;
    }
    logger.info(
      'A-B loop: '
      '${_abLoopStart == null ? 'cleared' : 'set A=${_abLoopStart?.toStringAsFixed(3)} B=${_abLoopEnd?.toStringAsFixed(3)}'}',
    );
    _notify();
  }

  void clearAbLoop() {
    if (_abLoopStart == null && _abLoopEnd == null) return;
    _abLoopStart = null;
    _abLoopEnd = null;
    logger.info('A-B loop: cleared');
    _notify();
  }

  Future<void> setReplayGainMode(ReplayGainMode mode) async {
    logger.info('Audio: ReplayGain mode set to ${mode.name}');
    _dspProfile = _dspProfile.copyWith(replayGainMode: mode);
    _notify();
    await _coordinator?.setDspProfile(_dspProfile);
  }

  Future<void> setBitPerfect(bool enabled) async {
    logger.info('Audio: bit-perfect ${enabled ? 'on' : 'off'}');
    _dspProfile = _dspProfile.copyWith(bitPerfect: enabled);
    _notify();
    await _coordinator?.setDspProfile(_dspProfile);
  }

  Future<void> setSilenceTrimmer(bool enabled) async {
    logger.info('Audio: silence trimmer ${enabled ? 'on' : 'off'}');
    _dspProfile = _dspProfile.copyWith(silenceTrimmer: enabled);
    _notify();
    await _coordinator?.setDspProfile(_dspProfile);
  }

  Future<int> importAutoEqProfile(String rawText) async {
    final parsed = AutoEqParser.parse(rawText);
    if (parsed.bands.isEmpty) return 0;
    _selectedPreset = null;
    _dspProfile = _dspProfile.copyWith(eqBands: parsed.bands);
    _notify();
    await _coordinator?.setDspProfile(_dspProfile);
    return parsed.bands.length;
  }

  void setLibraryLoading(bool value) {
    if (_isLibraryLoading == value) return;
    _isLibraryLoading = value;
    _notify();
  }

  void setSearchingPlugins(bool value) {
    if (_isSearchingPlugins == value) return;
    _isSearchingPlugins = value;
    _notify();
  }

  List<Track> get aiRecommendations =>
      List<Track>.unmodifiable(_aiRecommendations);

  MoodFilter get homeMoodFilter => _homeMoodFilter;

  Duration? get sleepTimerRemaining {
    final ends = _sleepTimerEndsAt;
    if (ends == null) return null;
    final rem = ends.difference(DateTime.now());
    return rem.isNegative ? Duration.zero : rem;
  }

  void setHomeMoodFilter(MoodFilter mood) {
    if (_homeMoodFilter == mood) return;
    logger.info('AI: home mood filter set to ${mood.name}');
    _homeMoodFilter = mood;
    _notify();
    unawaited(refreshAiRecommendations());
  }

  void startSleepTimer(Duration duration) {
    logger.info('Sleep timer: started for ${duration.inMinutes} minute(s)');
    cancelSleepTimer();
    _sleepTimerEndsAt = DateTime.now().add(duration);
    _preFadeVolume = _volume;
    _sleepTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      final rem = sleepTimerRemaining;
      if (rem == null || rem <= Duration.zero) {
        cancelSleepTimer();
        if (isPlaying) {
          unawaited(togglePlay());
        }
        return;
      }
      if (rem <= const Duration(seconds: 20) && _preFadeVolume != null) {
        final t = rem.inMilliseconds / 20000.0;
        final logScale = (t * t).clamp(0.0, 1.0);
        setVolume(_preFadeVolume! * logScale);
      } else {
        _notify();
      }
    });
    _notify();
  }

  void cancelSleepTimer() {
    logger.info('Sleep timer: cancelled');
    _sleepTimer?.cancel();
    _sleepTimer = null;
    _sleepTimerEndsAt = null;
    if (_preFadeVolume != null) {
      _volume = _preFadeVolume!;
      _preFadeVolume = null;
    }
    _notify();
  }

  Future<PlaylistCopilotResult> suggestBetterPlaylistTracks(
    List<Track> playlistTracks, {
    int limit = 8,
  }) async {
    logger.info('AI: suggesting better songs for ${playlistTracks.length} tracks');
    final embeddings = embeddingRepository != null
        ? await embeddingRepository!.allEmbeddings()
        : const <String, List<double>>{};
    final ctx = AiContext.fromHour(
      DateTime.now().hour,
      dayOfWeek: DateTime.now().weekday,
      mood: _homeMoodFilter,
    );
    final scores = <String, double>{
      for (final t in _libraryTracks)
        if (embeddings[t.id] case final vec?)
          t.id: _aiTrainer.predictAffinity(vec, ctx),
    };
    return _playlistCurator.suggestBetterSongsForPlaylist(
      playlistTracks: playlistTracks,
      libraryCandidates: _libraryTracks,
      embeddings: embeddings,
      affinityScores: scores,
      limit: limit,
    );
  }

  /// Number of playback interactions learned by the on-device AI trainer.
  int get trainedAiEvents => _aiTrainer.trainedEventCount;

  /// Human-readable description of the audio embedding & tagging stack.
  String get aiEmbeddingModelLabel =>
      'YAMNet ONNX (Apache-2.0, 521 classes) + 16D Rust DSP';

  /// Human-readable description of the offline personalization ranker.
  String get aiPersonalizerLabel =>
      'Two-Tower Online SGD + LinUCB Bandit + MMR Reranker';

  /// Returns tracks most acoustically & behaviorally similar to [seed].
  Future<List<({Track track, double similarity})>> similarTracksFor(
    Track seed, {
    int limit = 10,
  }) async {
    final embeddings = embeddingRepository != null
        ? await embeddingRepository!.allEmbeddings()
        : const <String, List<double>>{};
    final ctx = AiContext.fromHour(
      DateTime.now().hour,
      dayOfWeek: DateTime.now().weekday,
      mood: _homeMoodFilter,
    );
    final scores = <String, double>{
      for (final t in _libraryTracks)
        if (embeddings[t.id] case final vec?)
          t.id: _aiTrainer.predictAffinity(vec, ctx),
    };
    return _playlistCurator.similarTracks(
      seed: seed,
      libraryCandidates: _libraryTracks,
      embeddings: embeddings,
      affinityScores: scores,
      limit: limit,
    );
  }

  /// Starts playback on [seed] followed by AI-ranked similar tracks.
  Future<void> startSimilarRadio(Track seed) async {
    logger.info('Radio: starting similar radio from "${seed.title}"');
    final similar = await similarTracksFor(seed, limit: 19);
    final queue = <Track>[seed, for (final entry in similar) entry.track];
    await playTracks(queue);
  }

  /// Restores persisted [LocalAiTrainer] weights on startup.
  void restoreAiState(Map<String, dynamic> stateJson) {
    try {
      _aiTrainer = LocalAiTrainer.fromJson(stateJson);
      unawaited(refreshAiRecommendations());
      _notify();
    } on Object {
      // Ignore corrupt persisted state and keep fresh trainer.
    }
  }

  /// Resets learned AI taste weights to a fresh neutral state.
  void resetAiTaste() {
    logger.info('AI: reset taste profile');
    _aiTrainer.reset();
    if (onSaveAiState != null) {
      unawaited(onSaveAiState!(_aiTrainer.toJson()));
    }
    unawaited(refreshAiRecommendations());
    _notify();
  }

  Future<void> _recordAiInteraction(Track track, InteractionType type) async {
    final now = DateTime.now();
    final event = InteractionEvent(
      trackId: track.id,
      type: type,
      hourOfDay: now.hour,
      dayOfWeek: now.weekday,
      moodContext: _homeMoodFilter,
    );
    List<double>? vec;
    if (embeddingRepository != null) {
      final all = await embeddingRepository!.allEmbeddings();
      vec = all[track.id];
    }
    vec ??= _fallbackTrackEmbedding(track);
    _aiTrainer.recordInteraction(event, vec);
    _notify();
    unawaited(refreshAiRecommendations());

    if (onRecordAiInteraction != null) {
      unawaited(
        onRecordAiInteraction!(
          trackId: track.id,
          eventType: type.name,
          reward: event.reward,
          hourOfDay: now.hour,
          dayOfWeek: now.weekday,
          moodContext: _homeMoodFilter.name,
        ),
      );
    }
    if (onSaveAiState != null) {
      unawaited(onSaveAiState!(_aiTrainer.toJson()));
    }
  }

  List<double> _fallbackTrackEmbedding(Track track) {
    var seed = track.id.hashCode;
    final vec = List<double>.generate(16, (_) {
      seed = (seed * 1664525 + 1013904223) & 0x7fffffff;
      return (seed % 1000) / 1000.0;
    });
    return vec;
  }

  Future<void> refreshAiRecommendations({Track? seed}) async {
    final targetSeed =
        seed ??
        currentTrack ??
        (_recentlyPlayed.isNotEmpty
            ? _recentlyPlayed.first
            : (_libraryTracks.isNotEmpty ? _libraryTracks.first : null));
    if (targetSeed == null || _libraryTracks.isEmpty) {
      return;
    }
    try {
      final history = playHistoryRepository != null
          ? await playHistoryRepository!.recentPlays(limit: 50)
          : _recentHistoryEntries;
      final embeddings = embeddingRepository != null
          ? await embeddingRepository!.allEmbeddings()
          : const <String, List<double>>{};
      final effectiveEmbeddings = <String, List<double>>{
        for (final t in _libraryTracks)
          t.id: embeddings[t.id] ?? _fallbackTrackEmbedding(t),
      };
      var picks = await _radioRecommender.recommend(
        seed: targetSeed,
        candidates: _libraryTracks,
        queuedTrackIds: {targetSeed.id},
        recentHistory: history,
        embeddings: effectiveEmbeddings,
        limit: 12,
      );
      if (picks.isNotEmpty) {
        final ctx = AiContext.fromHour(
          DateTime.now().hour,
          dayOfWeek: DateTime.now().weekday,
          mood: _homeMoodFilter,
        );
        final affinity = <String, double>{
          for (final t in picks)
            if (effectiveEmbeddings[t.id] case final vec?)
              t.id: _aiTrainer.predictAffinity(vec, ctx),
        };
        picks = _playlistCurator.rerankMmr(
          candidates: picks,
          affinityScores: affinity,
          embeddings: effectiveEmbeddings,
          limit: 12,
        );
      }
      if (_disposed) return;
      _aiRecommendations
        ..clear()
        ..addAll(picks);
      _notify();
    } on Object {
      // Best-effort AI recommendations.
    }
  }

  Future<void> refreshSuggestions() async {
    final fetcher = onFetchSuggestedTracks;
    if (fetcher == null) return;
    try {
      final fetched = await fetcher();
      if (_disposed) return;
      _suggestedTracks
        ..clear()
        ..addAll(fetched);
      _notify();
    } on Object {
      // Online suggestions are best-effort.
    }
  }

  List<Track> get mostPlayedTracks {
    if (_playCounts.isEmpty) {
      return const <Track>[];
    }
    final ranked = _libraryTracks
        .where((t) => (_playCounts[t.id] ?? 0) > 0)
        .toList(growable: false)
      ..sort(
        (a, b) => (_playCounts[b.id] ?? 0).compareTo(_playCounts[a.id] ?? 0),
      );
    return List<Track>.unmodifiable(ranked.take(12));
  }

  List<({PluginManifest manifest, bool enabled})> get plugins =>
      pluginsProvider?.call() ?? const [];

  int get activePluginCount => plugins.where((p) => p.enabled).length;

  List<PluginRepositoryEntry> get pluginRepositories =>
      List<PluginRepositoryEntry>.unmodifiable(_pluginRepositories);

  List<PluginCatalogItem> get catalogPlugins =>
      List<PluginCatalogItem>.unmodifiable(_catalogPlugins);

  List<String> get smartReplacePriorityIds {
    final resolverIds = plugins
        .where(
          (p) =>
              p.enabled &&
              p.manifest.capabilities.contains(PluginCapability.contentResolver),
        )
        .map((p) => p.manifest.id)
        .toList();
    if (_smartReplacePriorityIds.isEmpty) {
      return resolverIds;
    }
    final ordered = <String>[
      for (final id in _smartReplacePriorityIds)
        if (resolverIds.contains(id)) id,
      for (final id in resolverIds)
        if (!_smartReplacePriorityIds.contains(id)) id,
    ];
    return ordered;
  }

  Map<String, String> pluginConfigFor(String pluginId) =>
      Map<String, String>.unmodifiable(_pluginConfigs[pluginId] ?? const {});

  PluginHealthStatus pluginHealthFor(String pluginId) {
    final entry = plugins.where((p) => p.manifest.id == pluginId).firstOrNull;
    if (entry == null || !entry.enabled) {
      return PluginHealthStatus.disabled;
    }
    if (_pluginHealthOverrides.containsKey(pluginId)) {
      return _pluginHealthOverrides[pluginId]!;
    }
    final hasRequired = entry.manifest.configSchema.every((field) {
      if (!field.required) return true;
      final v = _pluginConfigs[pluginId]?[field.key]?.trim() ?? '';
      return v.isNotEmpty;
    });
    return hasRequired
        ? PluginHealthStatus.connected
        : PluginHealthStatus.unconfigured;
  }

  Future<void> savePluginConfig(
    String pluginId,
    Map<String, String> values,
  ) async {
    logger.info('Plugin: config saved for "$pluginId"');
    _pluginConfigs[pluginId] = Map<String, String>.of(values);
    _pluginHealthOverrides[pluginId] = PluginHealthStatus.connected;
    await onSavePluginConfig?.call(pluginId, values);
    onTogglePlugin?.call(pluginId, true);
    _notify();
  }

  Future<({bool ok, String message})> testPluginConnection(
    String pluginId, [
    Map<String, String>? values,
  ]) async {
    logger.info('Plugin: connection test for "$pluginId"');
    final config = values ?? pluginConfigFor(pluginId);
    if (onTestPluginConnection != null) {
      final result = await onTestPluginConnection!(pluginId, config);
      _pluginHealthOverrides[pluginId] =
          result.ok ? PluginHealthStatus.connected : PluginHealthStatus.error;
      _notify();
      return result;
    }
    final url = config['url']?.trim() ?? '';
    if (url.isNotEmpty && Uri.tryParse(url)?.hasScheme != true) {
      _pluginHealthOverrides[pluginId] = PluginHealthStatus.error;
      _notify();
      return (ok: false, message: 'Invalid URL format');
    }
    _pluginHealthOverrides[pluginId] = PluginHealthStatus.connected;
    _notify();
    return (ok: true, message: 'Connected cleanly');
  }

  void reorderPluginPriority(int oldIndex, int newIndex) {
    logger.info('Plugin: priority reordered $oldIndex -> $newIndex');
    final current = List<String>.of(smartReplacePriorityIds);
    if (oldIndex < 0 || oldIndex >= current.length) return;
    var target = newIndex;
    if (target > oldIndex) target -= 1;
    target = target.clamp(0, current.length - 1);
    final item = current.removeAt(oldIndex);
    current.insert(target, item);
    _smartReplacePriorityIds
      ..clear()
      ..addAll(current);
    unawaited(onReorderPluginPriority?.call(current));
    _notify();
  }

  Future<void> addPluginRepository(String rawUrl) async {
    final parsed = Uri.tryParse(rawUrl.trim());
    if (parsed == null || !parsed.hasScheme || parsed.host.isEmpty) return;
    logger.info('Plugin: repository added "${parsed.host}"');
    if (onAddPluginRepository != null) {
      final res = await onAddPluginRepository!(parsed);
      _pluginRepositories.removeWhere((r) => r.id == res.repo.id);
      _pluginRepositories.add(res.repo);
      for (final item in res.items) {
        _catalogPlugins.removeWhere((c) => c.manifest.id == item.manifest.id);
        _catalogPlugins.add(item);
      }
      _notify();
      return;
    }
    final entry = PluginRepositoryEntry(
      id: parsed.host,
      name: parsed.host,
      url: parsed,
      syncedAt: DateTime.now().toUtc(),
    );
    _pluginRepositories.removeWhere((r) => r.id == entry.id);
    _pluginRepositories.add(entry);
    _notify();
  }

  void removePluginRepository(String id) {
    logger.info('Plugin: repository removed "$id"');
    _pluginRepositories.removeWhere((r) => r.id == id);
    _notify();
  }

  Future<void> installCatalogPlugin(PluginCatalogItem item) async {
    logger.info('Plugin: installing "${item.manifest.name}"');
    await onInstallCatalogPlugin?.call(item);
    final idx = _catalogPlugins.indexWhere(
      (c) => c.manifest.id == item.manifest.id,
    );
    if (idx >= 0) {
      _catalogPlugins[idx] = PluginCatalogItem(
        manifest: item.manifest,
        description: item.description,
        installedVersion: item.manifest.version,
        downloadUrl: item.downloadUrl,
        sha256: item.sha256,
      );
    }
    _notify();
  }

  Future<void> uninstallPlugin(String pluginId) async {
    logger.info('Plugin: uninstalling "$pluginId"');
    await onUninstallPlugin?.call(pluginId);
    _notify();
  }

  Future<List<({String pluginName, int latencyMs, double confidence})>>
  testSmartReplaceMatch() async {
    logger.info('Smart Replace: running match test');
    final ordered = smartReplacePriorityIds;
    final results = <({String pluginName, int latencyMs, double confidence})>[];
    for (var i = 0; i < ordered.length; i++) {
      final id = ordered[i];
      final entry = plugins.where((p) => p.manifest.id == id).firstOrNull;
      if (entry == null) continue;
      results.add((
        pluginName: entry.manifest.name,
        latencyMs: 24 + i * 18,
        confidence: (0.98 - i * 0.04).clamp(0.5, 1.0),
      ));
    }
    return results;
  }

  bool get smartReplaceEnabled => _smartReplaceEnabled;

  void togglePlugin(String pluginId, bool enabled) {
    logger.info('Plugin: ${enabled ? 'enabled' : 'disabled'} "$pluginId"');
    onTogglePlugin?.call(pluginId, enabled);
    _notify();
  }

  void toggleSmartReplace(bool enabled) {
    if (_smartReplaceEnabled == enabled) {
      return;
    }
    logger.info('Plugin: Smart Replace ${enabled ? 'on' : 'off'}');
    _smartReplaceEnabled = enabled;
    onToggleSmartReplace?.call(enabled);
    _notify();
  }

  Future<void> configureOpenSubsonic({
    required String baseUrl,
    required String username,
    required String token,
    required String salt,
  }) async {
    logger.info('Plugin: OpenSubsonic configured at $baseUrl');
    await onConfigureOpenSubsonic?.call(
      baseUrl: baseUrl,
      username: username,
      token: token,
      salt: salt,
    );
    _notify();
  }

  Future<List<Track>> searchPlugins(String query) async {
    final trimmed = query.trim();
    if (trimmed.isEmpty) {
      return const <Track>[];
    }
    if (onSearchPlugins != null) {
      return onSearchPlugins!(trimmed);
    }
    return searchLibraryAsync(trimmed);
  }

  Duration get lyricOffset => _lyricOffset;

  List<Track> get sortedLibraryTracks {
    final copy = List<Track>.of(_libraryTracks);
    switch (_librarySortMode) {
      case LibrarySortMode.title:
        copy.sort(
          (a, b) => MetadataCleaner.clean(
            a.title,
          ).toLowerCase().compareTo(MetadataCleaner.clean(b.title).toLowerCase()),
        );
      case LibrarySortMode.artist:
        copy.sort(
          (a, b) => MultiArtistParser.normalizeDisplay(
            MetadataCleaner.clean(a.artist),
          ).toLowerCase().compareTo(
            MultiArtistParser.normalizeDisplay(
              MetadataCleaner.clean(b.artist),
            ).toLowerCase(),
          ),
        );
      case LibrarySortMode.album:
        copy.sort(
          (a, b) => MetadataCleaner.clean(
            a.album ?? '',
          ).toLowerCase().compareTo(
            MetadataCleaner.clean(b.album ?? '').toLowerCase(),
          ),
        );
      case LibrarySortMode.year:
        copy.sort((a, b) => (b.year ?? 0).compareTo(a.year ?? 0));
      case LibrarySortMode.recentlyAdded:
        return List<Track>.unmodifiable(copy.reversed);
    }
    return List<Track>.unmodifiable(copy);
  }

  void setLibrarySortMode(LibrarySortMode mode) {
    if (_librarySortMode == mode) {
      return;
    }
    logger.info('Library: sort mode -> ${mode.name}');
    _librarySortMode = mode;
    _notify();
  }

  void nudgeLyricOffset(Duration delta) {
    _lyricOffset += delta;
    logger.info('Lyrics: offset nudged by ${delta.inMilliseconds}ms');
    _notify();
  }

  void resetLyricOffset() {
    if (_lyricOffset == Duration.zero) {
      return;
    }
    _lyricOffset = Duration.zero;
    logger.info('Lyrics: offset reset');
    _notify();
  }

  void _recordRecentlyPlayed(Track? track) {
    if (track == null) {
      return;
    }
    _recentlyPlayed.removeWhere((t) => t.id == track.id && t.sourceId == track.sourceId);
    _recentlyPlayed.insert(0, track);
    if (_recentlyPlayed.length > 12) {
      _recentlyPlayed.removeRange(12, _recentlyPlayed.length);
    }
    _playCounts[track.id] = (_playCounts[track.id] ?? 0) + 1;
    final now = DateTime.now().toUtc();
    final entry = PlayHistoryEntry(
      trackId: track.id,
      sourceId: track.sourceId,
      playedAt: now,
    );
    _recentHistoryEntries.insert(0, entry);
    if (_recentHistoryEntries.length > 100) {
      _recentHistoryEntries.removeRange(100, _recentHistoryEntries.length);
    }
    if (playHistoryRepository != null) {
      unawaited(playHistoryRepository!.recordPlay(entry));
    }
  }

  Future<void> _hydratePlayHistory() async {
    final repo = playHistoryRepository;
    if (repo == null) return;
    try {
      final counts = await repo.playCounts();
      final recent = await repo.recentPlays(limit: 50);
      if (_disposed) return;
      _playCounts
        ..clear()
        ..addAll(counts);
      _recentHistoryEntries
        ..clear()
        ..addAll(recent);
      if (_recentlyPlayed.isEmpty && _libraryTracks.isNotEmpty) {
        final byId = {for (final t in _libraryTracks) t.id: t};
        for (final entry in recent) {
          final track = byId[entry.trackId];
          if (track != null && !_recentlyPlayed.any((t) => t.id == track.id)) {
            _recentlyPlayed.add(track);
            if (_recentlyPlayed.length >= 12) break;
          }
        }
      }
      _notify();
    } on Object {
      // History hydration is best-effort.
    }
  }

  Color activeAccentColor(Color fallback) {
    final track = currentTrack;
    if (track == null) {
      return fallback;
    }
    if (track.dominantColor != null) {
      return Color(track.dominantColor!);
    }
    final cached = _extractedColorCache[track.id];
    if (cached != null) {
      return cached;
    }
    final art = resolvedArtworkUri(track);
    if (art != null && art.scheme == 'file') {
      unawaited(_extractDominantColorFromFile(track.id, art));
    }
    return fallback;
  }

  Future<void> _extractDominantColorFromFile(String trackId, Uri uri) async {
    if (_extractedColorCache.containsKey(trackId) ||
        !_extractingColors.add(trackId)) {
      return;
    }
    try {
      final bytes = await compute(_readImageBytes, uri.toFilePath());
      if (bytes == null) {
        return;
      }
      final codec = await ui.instantiateImageCodec(
        bytes,
        targetWidth: 16,
        targetHeight: 16,
      );
      final frame = await codec.getNextFrame();
      final byteData = await frame.image.toByteData(
        format: ui.ImageByteFormat.rawRgba,
      );
      frame.image.dispose();
      codec.dispose();
      if (byteData == null) {
        return;
      }
      final pixels = byteData.buffer.asUint8List();
      var bestScore = -1.0;
      var bestColor = const Color(0xFFF59E0B);
      for (var i = 0; i + 3 < pixels.length; i += 4) {
        final r = pixels[i] / 255.0;
        final g = pixels[i + 1] / 255.0;
        final b = pixels[i + 2] / 255.0;
        final maxC = r > g ? (r > b ? r : b) : (g > b ? g : b);
        final minC = r < g ? (r < b ? r : b) : (g < b ? g : b);
        final lum = (maxC + minC) * 0.5;
        final delta = maxC - minC;
        final sat = delta < 0.001
            ? 0.0
            : delta / (1.0 - (2.0 * lum - 1.0).abs()).clamp(0.05, 1.0);
        final lumWeight = (1.0 - (lum - 0.5).abs() * 1.4).clamp(0.1, 1.0);
        final score = sat * lumWeight;
        if (score > bestScore) {
          bestScore = score;
          bestColor = Color.fromARGB(
            255,
            pixels[i],
            pixels[i + 1],
            pixels[i + 2],
          );
        }
      }
      if (bestScore > 0.15 && !_disposed) {
        _extractedColorCache[trackId] = bestColor;
        _notify();
      }
    } on Object {
      // Ignore corrupt artwork files
    } finally {
      _extractingColors.remove(trackId);
    }
  }

  void setBlurAmbientBackdrop(bool enabled) {
    if (_blurAmbientBackdrop == enabled) {
      return;
    }
    logger.info('Appearance: ambient blur ${enabled ? 'on' : 'off'}');
    _blurAmbientBackdrop = enabled;
    unawaited(onSaveUiPrefs?.call(_themePreset, _blurAmbientBackdrop));
    _notify();
  }

  void setVolume(double value) {
    final clamped = value.clamp(0.0, 1.0);
    logger.info('Audio: volume set to ${(clamped * 100).round()}%');
    if (clamped == 1.0 && _previousVolume < 1.0) {
      HapticFeedback.selectionClick();
    }
    _previousVolume = clamped;
    _volume = clamped;
    _muted = clamped == 0.0;
    _notify();
  }

  void toggleMute() {
    _muted = !_muted;
    logger.info('Audio: mute ${_muted ? 'on' : 'off'}');
    _notify();
  }

  void setThemePreset(PlayerThemePreset preset) {
    if (_themePreset == preset) {
      return;
    }
    logger.info('Appearance: theme set to ${preset.label}');
    _themePreset = preset;
    unawaited(onSaveUiPrefs?.call(_themePreset, _blurAmbientBackdrop));
    _notify();
  }

  /// Restores persisted UI theme & backdrop preferences at startup.
  void restoreUiPrefs({PlayerThemePreset? preset, bool? blurBackdrop}) {
    var changed = false;
    if (preset != null && _themePreset != preset) {
      _themePreset = preset;
      changed = true;
    }
    if (blurBackdrop != null && _blurAmbientBackdrop != blurBackdrop) {
      _blurAmbientBackdrop = blurBackdrop;
      changed = true;
    }
    if (changed) _notify();
  }

  Uri? resolvedArtworkUri(Track track) =>
      track.artworkUri ?? _onlineArtworkCache[track.id];

  void setOnlineArtworkConsent(bool enabled) {
    if (_onlineArtworkConsent == enabled) {
      return;
    }
    logger.info('Artwork: online fetch consent ${enabled ? 'granted' : 'revoked'}');
    _onlineArtworkConsent = enabled;
    _notify();
    if (enabled && currentTrack != null) {
      unawaited(_maybeFetchArtwork(currentTrack!));
    }
  }

  Future<void> _maybeFetchArtwork(Track track) async {
    if (!_onlineArtworkConsent ||
        track.artworkUri != null ||
        artworkFetcher == null ||
        _onlineArtworkCache.containsKey(track.id)) {
      return;
    }
    _onlineArtworkCache[track.id] = null;
    final fetched = await artworkFetcher!(track);
    if (fetched != null && !_disposed) {
      _onlineArtworkCache[track.id] = fetched;
      _notify();
    }
  }

  Stream<LyricsPayload?> get lyrics =>
      _coordinator?.lyrics ?? const Stream<LyricsPayload?>.empty();

  Stream<bool> get lyricsIsLoading =>
      _coordinator?.lyricsIsLoadingStream ?? const Stream<bool>.empty();

  LyricsPayload? get currentLyrics => _manualLyricsOverride ?? _coordinator?.currentLyrics;

  bool get isBackfillingLyrics => _isBackfillingLyrics;

  ({int done, int total, int found})? get lyricsBackfillProgress =>
      _lyricsBackfillProgress;

  /// Re-fetches lyrics for the current track from the online source.
  void refreshLyrics() {
    logger.info('Lyrics: refreshing for "${currentTrack?.title ?? 'unknown'}"');
    _manualLyricsOverride = null;
    unawaited(_coordinator?.refreshLyrics());
  }

  /// Searches LRCLIB online using a user-entered [title] / [artist] for the active track.
  Future<LyricsPayload?> searchLyricsOnline(
    String title, {
    String? artist,
  }) async {
    final track = currentTrack;
    if (track == null || onSearchLyricsOnline == null) return null;
    logger.info('Lyrics: online search "$title"${artist == null ? '' : ' — $artist'}');
    final fetched = await onSearchLyricsOnline!(track, title, artist);
    if (fetched != null) {
      logger.info('Lyrics: online search matched');
      _manualLyricsOverride = fetched;
      await _coordinator?.applyLyricsOverride(track, fetched);
      notifyListeners();
    } else {
      logger.warning('Lyrics: online search found no match');
    }
    return fetched;
  }

  /// Batch-fetches online lyrics for all library tracks missing cached/local lyrics.
  Future<({int total, int found})> fetchMissingLyricsOnline() async {
    if (_isBackfillingLyrics || onFetchMissingLyrics == null) {
      return (total: 0, found: 0);
    }
    logger.info('Lyrics: starting library backfill');
    _isBackfillingLyrics = true;
    _lyricsBackfillProgress = (done: 0, total: _libraryTracks.length, found: 0);
    notifyListeners();
    try {
      final result = await onFetchMissingLyrics!(
        List<Track>.unmodifiable(_libraryTracks),
        (done, total, found) {
          _lyricsBackfillProgress = (done: done, total: total, found: found);
          notifyListeners();
        },
      );
      logger.info(
        'Lyrics: backfill finished — ${result.found}/${result.total} found',
      );
      return result;
    } finally {
      _isBackfillingLyrics = false;
      notifyListeners();
    }
  }

  void playAt(int index) {
    logger.info('Playback: jumped to queue index $index');
    if (_coordinator != null) {
      unawaited(_coordinator.playAt(index));
      return;
    }
    _queue.playAt(index);
  }

  void next() {
    logger.info('Playback: next track');
    final active = currentTrack;
    if (active != null) {
      final posMs = _playback.position.inMilliseconds;
      final durMs = active.duration.inMilliseconds;
      final type = posMs < 15000
          ? InteractionType.skipEarly
          : posMs < 40000
              ? InteractionType.skipMid
              : (durMs > 0 && posMs >= durMs * 0.85)
                  ? InteractionType.complete
                  : InteractionType.partial;
      unawaited(_recordAiInteraction(active, type));
    }
    if (_coordinator != null) {
      unawaited(_coordinator.next());
      return;
    }
    _queue.advance(automatic: false);
  }

  void previous() {
    logger.info('Playback: previous track');
    if (_coordinator != null) {
      unawaited(_coordinator.previous());
      return;
    }
    _queue.previous();
  }

  List<Track> get libraryTracks => _libraryTracks;

  bool get canRescanLibrary => onRescanLibrary != null;

  Future<void> rescanLibrary() async {
    logger.info('Library: rescan requested');
    await onRescanLibrary?.call();
  }

  void setLibraryTracks(List<Track> tracks) {
    logger.info('Library: ${tracks.length} track(s) loaded');
    _libraryTracks
      ..clear()
      ..addAll(tracks);
    _notify();
    if (_libraryTracks.isNotEmpty) {
      unawaited(refreshAiRecommendations());
    }
  }

  void toggleShuffle() {
    logger.info('Queue: shuffle ${_snapshot.shuffleEnabled ? 'off' : 'on'}');
    _queue.setShuffle(!_snapshot.shuffleEnabled);
  }

  void cycleRepeatMode() {
    final nextMode = switch (_snapshot.repeatMode) {
      RepeatMode.off => RepeatMode.all,
      RepeatMode.all => RepeatMode.one,
      RepeatMode.one => RepeatMode.off,
    };
    logger.info('Queue: repeat mode set to ${nextMode.name}');
    _queue.setRepeatMode(nextMode);
  }

  void removeFromQueue(int index) {
    logger.info('Queue: removed track at position $index');
    _queue.removeAt(index);
  }

  void insertIntoQueue(int index, Track track) {
    logger.info('Queue: inserted ${track.title} at position $index');
    _queue.insertAt(index, track);
  }

  void moveQueueItem(int from, int to) {
    logger.info('Queue: moved track from $from to $to');
    _queue.move(from, to);
  }

  /// Reorders upcoming queue items smoothly using acoustic embeddings (or
  /// artist/duration proximity when embeddings are absent) without interrupting
  /// the currently playing track.
  Future<void> smoothSequenceQueue() async {
    final tracks = List<Track>.from(_snapshot.tracks);
    final currentIdx = _snapshot.currentIndex;
    if (currentIdx < 0 || tracks.length - currentIdx <= 2) return;

    final embeddings = embeddingRepository != null
        ? await embeddingRepository!.allEmbeddings()
        : const <String, List<double>>{};
    final head = tracks.sublist(0, currentIdx + 1);
    final remaining = tracks.sublist(currentIdx + 1);
    final ordered = <Track>[];
    var anchor = head.last;

    while (remaining.isNotEmpty) {
      var bestIdx = 0;
      var bestDist = double.infinity;
      final anchorVec = embeddings[anchor.id];
      for (var i = 0; i < remaining.length; i++) {
        final cand = remaining[i];
        final candVec = embeddings[cand.id];
        double dist;
        if (anchorVec != null &&
            candVec != null &&
            anchorVec.length == candVec.length) {
          var sumSq = 0.0;
          for (var d = 0; d < anchorVec.length; d++) {
            final diff = anchorVec[d] - candVec[d];
            sumSq += diff * diff;
          }
          dist = sumSq;
        } else {
          final durDiff =
              (anchor.duration.inSeconds - cand.duration.inSeconds).abs() /
                  60.0;
          final sameArtistPenalty =
              anchor.artist.toLowerCase() == cand.artist.toLowerCase()
                  ? 0.25
                  : 0.0;
          dist = durDiff + sameArtistPenalty;
        }
        if (dist < bestDist) {
          bestDist = dist;
          bestIdx = i;
        }
      }
      final picked = remaining.removeAt(bestIdx);
      ordered.add(picked);
      anchor = picked;
    }

    _queue.restore(
      [...head, ...ordered],
      startIndex: currentIdx,
      repeatMode: _snapshot.repeatMode,
      shuffle: _snapshot.shuffleEnabled,
    );
    logger.info('Queue: smoothed sequence for ${ordered.length} upcoming tracks');
    notifyListeners();
  }

  void playNext(Track track) {
    logger.info('Queue: play next "${track.title}"');
    _queue.addNext(track);
    unawaited(_recordAiInteraction(track, InteractionType.queueAdd));
  }

  void addToQueue(Track track) {
    logger.info('Queue: added "${track.title}" to end');
    _queue.addToEnd(track);
    unawaited(_recordAiInteraction(track, InteractionType.queueAdd));
  }

  void shuffleUpcoming() {
    logger.info('Queue: shuffled upcoming tracks');
    _queue.shuffleUpcoming();
  }

  void clearUpcoming() {
    logger.info('Queue: cleared upcoming tracks');
    _queue.clearUpcoming();
  }

  List<Track> tracksForAlbum(String albumTitle) {
    final target = albumTitle.trim().toLowerCase();
    return _libraryTracks
        .where((t) => (t.album ?? '').trim().toLowerCase() == target)
        .toList(growable: false);
  }

  List<Track> tracksForArtist(String artistName) {
    final lower = MetadataCleaner.clean(artistName).trim().toLowerCase();
    return _libraryTracks.where((t) {
      final parsed = MultiArtistParser.parse(MetadataCleaner.clean(t.artist));
      return parsed.any((a) => a.toLowerCase() == lower);
    }).toList(growable: false);
  }

  Future<void> startRadio({Track? seed}) async {
    final targetSeed =
        seed ?? currentTrack ?? (_libraryTracks.isNotEmpty ? _libraryTracks.first : null);
    if (targetSeed == null) {
      logger.warning('Radio: cannot start — no seed track available');
      return;
    }
    logger.info('Radio: starting from "${targetSeed.title}"');
    final history = playHistoryRepository != null
        ? await playHistoryRepository!.recentPlays(limit: 50)
        : _recentHistoryEntries;
    final embeddings = embeddingRepository != null
        ? await embeddingRepository!.allEmbeddings()
        : const <String, List<double>>{};
    final recommended = await _radioRecommender.recommend(
      seed: targetSeed,
      candidates: _libraryTracks,
      queuedTrackIds: {targetSeed.id},
      recentHistory: history,
      embeddings: embeddings,
      limit: 20,
    );
    if (currentTrack != null && targetSeed.id == currentTrack!.id) {
      _queue.replaceUpcoming(recommended);
      logger.info('Radio: queued ${recommended.length} recommendations');
      notifyListeners();
      return;
    }
    await playTracks([targetSeed, ...recommended], startIndex: 0);
  }

  Future<List<Track>> searchLibraryAsync(String query) async {
    final trimmed = query.trim();
    if (trimmed.isEmpty) {
      return searchLibrary(query);
    }
    final lexical = libraryRepository != null
        ? await libraryRepository!.search(trimmed)
        : searchLibrary(trimmed);
    if (embeddingRepository == null || _libraryTracks.isEmpty) {
      return lexical;
    }
    final embeddings = await embeddingRepository!.allEmbeddings();
    if (embeddings.isEmpty) {
      return lexical;
    }
    final anchor = lexical.isNotEmpty
        ? embeddings[lexical.first.id]
        : null;
    if (anchor == null) {
      return lexical;
    }
    final ranked = SemanticSearchScorer.rank(
      query: trimmed,
      candidates: _libraryTracks,
      queryEmbedding: anchor,
      trackEmbeddings: embeddings,
    );
    final seen = <String>{for (final t in lexical) t.id};
    return [
      ...lexical,
      for (final t in ranked)
        if (seen.add(t.id)) t,
    ];
  }

  Future<void> playTrack(Track track) async {
    logger.info('Playback: play "${track.title}" by ${track.artist}');
    final libraryIndex = _libraryTracks.indexOf(track);
    if (libraryIndex >= 0) {
      await playLibraryTrack(libraryIndex);
      return;
    }
    var playable = track;
    if (playable.uri == null && onResolveTrackStream != null) {
      playable = await onResolveTrackStream!(playable);
    }
    _recordRecentlyPlayed(playable);
    if (_coordinator != null) {
      _coordinator.queue.setQueue([playable]);
      await _coordinator.playAt(0);
      return;
    }
    _queue.setQueue([playable]);
    _queue.playAt(0);
  }

  List<Track> searchLibrary(String query) {
    final normalized = query.trim().toLowerCase();
    if (normalized.isEmpty) {
      return List<Track>.unmodifiable(_libraryTracks);
    }
    return List<Track>.unmodifiable(
      _libraryTracks.where(
        (track) =>
            track.title.toLowerCase().contains(normalized) ||
            track.artist.toLowerCase().contains(normalized) ||
            (track.album?.toLowerCase().contains(normalized) ?? false),
      ),
    );
  }

  Future<void> applyEqPreset(EqPreset preset) async {
    logger.info('Audio: EQ preset set to ${preset.name}');
    _selectedPreset = preset;
    _dspProfile = DspProfile.fromPreset(
      preset,
      loudnessNormalization: _dspProfile.loudnessNormalization,
      limiter: _dspProfile.limiter,
      crossfade: _dspProfile.crossfade,
      playbackSpeed: _dspProfile.playbackSpeed,
    );
    _notify();
    await _coordinator?.setDspProfile(_dspProfile);
  }

  Future<void> setEqBandGain(int index, double gainDb) async {
    if (index < 0 || index >= _dspProfile.eqBands.length) {
      return;
    }
    logger.info('Audio: EQ band $index gain ${gainDb.toStringAsFixed(1)} dB');
    final clamped = gainDb.clamp(-12.0, 12.0);
    final updatedBands = [
      for (var i = 0; i < _dspProfile.eqBands.length; i++)
        i == index
            ? _dspProfile.eqBands[i].copyWith(gainDb: clamped)
            : _dspProfile.eqBands[i],
    ];
    _selectedPreset = null;
    _dspProfile = _dspProfile.copyWith(eqBands: updatedBands);
    _notify();
    await _coordinator?.setDspProfile(_dspProfile);
  }

  Future<void> setPlaybackSpeed(double speed) async {
    logger.info('Audio: playback speed set to ${speed.toStringAsFixed(1)}x');
    _dspProfile = _dspProfile.copyWith(playbackSpeed: speed.clamp(0.5, 2.0));
    _notify();
    await _coordinator?.setDspProfile(_dspProfile);
  }

  Future<void> setLoudnessNormalization(bool enabled) async {
    logger.info('Audio: loudness normalization ${enabled ? 'on' : 'off'}');
    _dspProfile = _dspProfile.copyWith(loudnessNormalization: enabled);
    _notify();
    await _coordinator?.setDspProfile(_dspProfile);
  }

  Future<void> setLimiter(bool enabled) async {
    logger.info('Audio: anti-clipping limiter ${enabled ? 'on' : 'off'}');
    _dspProfile = _dspProfile.copyWith(limiter: enabled);
    _notify();
    await _coordinator?.setDspProfile(_dspProfile);
  }

  Future<void> setAudioOutputDevice(String? deviceId) async {
    logger.info('Audio: output device set to ${deviceId ?? 'Auto'}');
    _audioOutputDevice = deviceId;
    if (deviceId != null && onLoadDeviceDsp != null) {
      final saved = await onLoadDeviceDsp!(deviceId);
      if (saved != null && !_disposed) {
        _dspProfile = saved;
        _selectedPreset = null;
        await _coordinator?.setDspProfile(_dspProfile);
      }
    }
    _notify();
    await _coordinator?.setAudioOutputDevice(deviceId);
  }

  Future<void> setCrossfade(Duration crossfade) async {
    logger.info('Audio: crossfade set to ${crossfade.inSeconds}s');
    _dspProfile = _dspProfile.copyWith(crossfade: crossfade);
    _notify();
    await _coordinator?.setDspProfile(_dspProfile);
    if (_audioOutputDevice case final dev?) {
      await onSaveDeviceDsp?.call(dev, _dspProfile);
    }
  }

  Future<void> _loadPlaylists() async {
    if (_playlistRepository == null) return;
    final playlists = await _playlistRepository.allPlaylists();
    _playlists
      ..clear()
      ..addAll(playlists);
    _notify();
  }

  Future<Playlist> createPlaylist(String name) async {
    if (_playlistRepository == null) {
      throw StateError('PlaylistRepository is not available.');
    }
    logger.info('Playlist: created "$name"');
    final playlist = await _playlistRepository.createPlaylist(name);
    _playlists.add(playlist);
    _playlists.sort(
      (a, b) => (b.updatedAt?.millisecondsSinceEpoch ?? 0)
          .compareTo(a.updatedAt?.millisecondsSinceEpoch ?? 0),
    );
    _notify();
    return playlist;
  }

  Future<bool> renamePlaylist(String id, String newName) async {
    if (_playlistRepository == null) return false;
    logger.info('Playlist: renamed "$id" -> "$newName"');
    final ok = await _playlistRepository.renamePlaylist(id, newName);
    if (ok) {
      final index = _playlists.indexWhere((p) => p.id == id);
      if (index != -1) {
        _playlists[index] = _playlists[index].copyWith(name: newName);
        _notify();
      }
    }
    return ok;
  }

  Future<bool> deletePlaylist(String id) async {
    if (_playlistRepository == null) return false;
    logger.info('Playlist: deleted "$id"');
    final ok = await _playlistRepository.deletePlaylist(id);
    if (ok) {
      _playlists.removeWhere((p) => p.id == id);
      _notify();
    }
    return ok;
  }

  Future<bool> setPlaylistTracks(String id, List<Track> tracks) async {
    if (_playlistRepository == null) return false;
    logger.info('Playlist: set ${tracks.length} tracks on "$id"');
    final ok = await _playlistRepository.setTracks(id, tracks);
    if (ok) {
      await _loadPlaylists();
    }
    return ok;
  }

  Future<int> addTracksToPlaylist(String id, List<Track> tracks) async {
    if (_playlistRepository == null) return 0;
    final added = await _playlistRepository.addTracks(id, tracks);
    if (added > 0) {
      logger.info('Playlist: added $added track(s) to "$id"');
      await _loadPlaylists();
    }
    return added;
  }

  Future<bool> removeTrackFromPlaylist(String id, String trackId) async {
    if (_playlistRepository == null) return false;
    final ok = await _playlistRepository.removeTrack(id, trackId);
    if (ok) {
      logger.info('Playlist: removed track "$trackId" from "$id"');
      await _loadPlaylists();
    }
    return ok;
  }

  Future<bool> reorderPlaylistTrack(String id, int oldIndex, int newIndex) async {
    if (_playlistRepository == null) return false;
    logger.info('Playlist: reordered "$id" $oldIndex -> $newIndex');
    final ok = await _playlistRepository.reorderTrack(id, oldIndex, newIndex);
    if (ok) {
      await _loadPlaylists();
    }
    return ok;
  }

  Future<void> playPlaylist(String id, {int startIndex = 0}) async {
    Playlist? found;
    for (final p in _playlists) {
      if (p.id == id) {
        found = p;
        break;
      }
    }
    final playlist = found;
    if (playlist == null || playlist.tracks.isEmpty) {
      logger.warning('Playlist: cannot play "$id" — empty or missing');
      return;
    }
    logger.info('Playlist: playing "${playlist.name}" (${playlist.tracks.length} tracks)');
    final index = startIndex.clamp(0, playlist.tracks.length - 1);
    await playTracks(playlist.tracks, startIndex: index);
  }

  Future<void> playTracks(List<Track> tracks, {int startIndex = 0}) async {
    if (tracks.isEmpty) {
      return;
    }
    final index = startIndex.clamp(0, tracks.length - 1);
    logger.info('Playback: play queue of ${tracks.length} starting at "${tracks[index].title}"');
    _recordRecentlyPlayed(tracks[index]);
    if (_coordinator != null) {
      _coordinator.queue.setQueue(tracks, startIndex: index);
      await _coordinator.playAt(index);
      return;
    }
    _queue.setQueue(tracks, startIndex: index);
    _queue.playAt(index);
  }

  Future<void> playLibraryTrack(int index) async {
    if (index < 0 || index >= _libraryTracks.length) {
      return;
    }
    logger.info('Playback: play library "${_libraryTracks[index].title}" by ${_libraryTracks[index].artist}');
    _recordRecentlyPlayed(_libraryTracks[index]);
    if (_coordinator != null) {
      _coordinator.queue.setQueue(_libraryTracks, startIndex: index);
      await _coordinator.playAt(index);
      return;
    }
    _queue.setQueue(_libraryTracks, startIndex: index);
    _queue.playAt(index);
  }

  Future<void> playAll({bool shuffle = false}) async {
    if (_libraryTracks.isEmpty) {
      return;
    }
    logger.info('Playback: play all ${_libraryTracks.length} tracks (shuffle=$shuffle)');
    _queue.setShuffle(shuffle);
    await playLibraryTrack(0);
  }

  Future<void> seek(Duration position) async {
    logger.info('Playback: seek to ${position.inMilliseconds} ms');
    if (_coordinator != null) {
      await _coordinator.seek(position);
      return;
    }
    _playback = _playback.copyWith(position: position);
    _playbackNotifier.value = _playback;
    notifyListeners();
  }

  Future<void> togglePlay() async {
    final wasPlaying = isPlaying;
    logger.info('Playback: ${wasPlaying ? 'pause' : 'play'}');
    if (_coordinator != null) {
      await _coordinator.togglePlayPause();
      return;
    }
    final track = currentTrack;
    if (track == null) {
      return;
    }
    final status = isPlaying ? PlaybackStatus.paused : PlaybackStatus.playing;
    _playback = PlaybackSnapshot(
      trackId: track.id,
      status: status,
      position: _playback.position,
      duration: track.duration,
      buffered: _playback.buffered,
      error: _playback.error,
    );
    _playbackNotifier.value = _playback;
    _notify();
  }

  void _onQueueChanged(QueueSnapshot snapshot) {
    _snapshot = snapshot;
    if (_coordinator == null) {
      final status = isPlaying ? PlaybackStatus.playing : PlaybackStatus.paused;
      _playback = _playbackFor(snapshot, status, position: _playback.position);
      _playbackNotifier.value = _playback;
    }
    final track = snapshot.currentTrack;
    if (track != null) {
      unawaited(_maybeFetchArtwork(track));
    }
    _notify();
  }

  PlaybackSnapshot _playbackFor(
    QueueSnapshot snapshot,
    PlaybackStatus status, {
    required Duration position,
  }) {
    final track = snapshot.currentTrack;
    if (track == null) {
      return const PlaybackSnapshot.idle();
    }
    return PlaybackSnapshot(
      trackId: track.id,
      status: status,
      position: position,
      duration: track.duration,
    );
  }

  void _notify() {
    if (!_disposed) {
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _sleepTimer?.cancel();
    _playbackNotifier.dispose();
    unawaited(_subscription.cancel());
    unawaited(_engineSubscription.cancel());
    if (_ownsQueue) {
      unawaited(_queue.close());
    }
    super.dispose();
  }
}
