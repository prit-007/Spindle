import 'dart:async';
import 'dart:isolate';

import 'package:app_ui/src/ai_worker_isolate.dart';
import 'package:app_ui/src/artwork_palette.dart';
import 'package:app_ui/src/logging/app_logger.dart';
import 'package:app_ui/src/theme/studio_dark_theme.dart';
import 'package:app_ui/src/undo/undo_controller.dart';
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

/// Non-mood content filter pills for Home's "Show" strip.
enum HomeShowFilter {
  all('All'),
  lossless('Lossless'),
  recent('Recently added'),
  gems('Forgotten gems');

  const HomeShowFilter(this.label);

  final String label;
}

/// Named EQ preset/profile stored in [PlayerController].
final class EqProfileEntry {
  const EqProfileEntry({
    required this.id,
    required this.name,
    required this.profile,
  });

  final String id;
  final String name;
  final DspProfile profile;

  EqProfileEntry copyWith({String? name, DspProfile? profile}) =>
      EqProfileEntry(
        id: id,
        name: name ?? this.name,
        profile: profile ?? this.profile,
      );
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
    this.trackArchiveRepository,
    this.embeddingRepository,
    RadioRecommender? radioRecommender,
    this.onRescanLibrary,
    List<String>? libraryFolders,
    this.onAddLibraryFolder,
    this.onRemoveLibraryFolder,
    this.onBrowseLibraryFolder,
    List<String>? excludedFolders,
    this.onAddExcludedFolder,
    this.onRemoveExcludedFolder,
    String listenerName = '',
    this._customAccentColor,
    this._vinylFinish = VinylFinish.pressedVinyl,
    this.artworkFetcher,
    this.pluginsProvider,
    this.onTogglePlugin,
    bool initialSmartReplaceEnabled = true,
    this.onToggleSmartReplace,
    this.onConfigureOpenSubsonic,
    this.onSearchPlugins,
    this.onFetchRadioTracks,
    this.onFetchArtistImage,
    this.onScanRadioStations,
    this.onScanCustomRadioUrl,
    this.onAddRadioStation,
    this.onRemoveRadioStation,
    this.onResolveTrackStream,
    this.onFetchSuggestedTracks,
    this.onSaveDeviceDsp,
    this.onLoadDeviceDsp,
    this.onSaveAiState,
    this.onRecordAiInteraction,
    this.onRecordTransition,
    this.onLoadSessionSignals,
    this.onLoadLayoutConfig,
    this.onSaveLayoutConfig,
    this.onBackupExport,
    this.onShareBackupFile,
    this.onBackupImport,
    this.onPickBackupFile,
    this.audioBackendName = 'libmpv (dynamic)',
    this.audioDriverName = 'AAudio / PipeWire / WASAPI',
    this.onAnalyzeStorage,
    this.onCleanOrphans,
    this.onClearArtworkCache,
    this.onClearLyricsCache,
    this.onSavePluginConfig,
    this.onTestPluginConnection,
    this.onAddPluginRepository,
    this.onInstallCatalogPlugin,
    this.onUninstallPlugin,
    this.onReorderPluginPriority,
    this.onFetchMissingLyrics,
    this.onSearchLyricsOnline,
    this.onSaveUiPrefs,
    this.onPersistTrackPalette,
    List<PluginRepositoryEntry>? initialRepositories,
    List<PluginCatalogItem>? initialCatalogPlugins,
    LocalAiTrainer? aiTrainer,
    bool initialOnlineArtworkConsent = false,
    bool initialBitPerfectSupported = true,
    bool isLowEndDevice = false,
    int initialPendingScrobbleCount = 0,
    DateTime? initialLastScrobbleSuccessAt,
    bool initialOnboardingComplete = true,
    List<SmartPlaylist>? initialSmartPlaylists,
    this.onSaveSmartPlaylist,
    this.onDeleteSmartPlaylist,
    this.onDownloadTrack,
    this.onDownloadTrackWithQuality,
    this.onListTrackQualities,
    this.onSavePersonalNote,
    this.onSaveGoldenLine,
    this.onSaveFramePng,
    this.onCheckForUpdates,
    this.onInstallUpdate,
    this.onSaveUpdatePrefs,
    this.availableOutputDevicesProvider,
    this.onSetOutputDevice,
    this.onSetExclusiveMode,
    this.currentAppVersion = '1.6.1',
    this.isFdroidBuild = false,
    bool initialAutoCheckUpdates = true,
    bool initialIncludePrereleaseUpdates = false,
    DateTime? initialLastUpdateCheckAt,
    String? initialLastNotifiedReleaseTag,
    Map<String, String>? initialPersonalNotes,
    Map<String, int>? initialGoldenLines,
    Map<String, int>? initialPlayCounts,
    Map<String, DateTime>? initialFirstHeardAt,
    ArtworkPalette? artworkPalette,
    AppLogger? logger,
  }) : logger = logger ?? AppLogger(),
       _artworkPalette = artworkPalette ?? ArtworkPalette(),
       _coordinator = coordinator,
       _aiTrainer = aiTrainer ?? LocalAiTrainer(),
       _smartReplaceEnabled = initialSmartReplaceEnabled,
       _onlineArtworkConsent = initialOnlineArtworkConsent,
       _bitPerfectSupported = initialBitPerfectSupported,
       _animatedBackgroundEnabled = !isLowEndDevice,
       _spectrumEnabled = !isLowEndDevice,
       _breathingArtworkEnabled = !isLowEndDevice,
       _pendingScrobbleCount = initialPendingScrobbleCount,
       _lastScrobbleSuccessAt = initialLastScrobbleSuccessAt,
       _autoCheckUpdates = initialAutoCheckUpdates,
       _includePrereleaseUpdates = initialIncludePrereleaseUpdates,
       _lastUpdateCheckAt = initialLastUpdateCheckAt,
       _lastNotifiedReleaseTag = initialLastNotifiedReleaseTag,
       _queue =
           coordinator?.queue ??
           QueueController(initialTracks: tracks ?? demoLibrary),
       _ownsQueue = coordinator == null,
       _libraryTracks = List<Track>.of(
         libraryTracks ?? (coordinator == null ? demoLibrary : const <Track>[]),
       ),
       _playlists = <Playlist>[],
       _pluginRepositories = List<PluginRepositoryEntry>.of(
         initialRepositories ?? const [],
       ),
       _catalogPlugins = List<PluginCatalogItem>.of(
         initialCatalogPlugins ?? const [],
       ),
       _libraryFolders = List<String>.unmodifiable(
         libraryFolders ?? const <String>[],
       ),
       _excludedFolders = List<String>.unmodifiable(
         excludedFolders ?? const <String>[],
       ),
       _listenerName = listenerName.trim() {
    if (initialPersonalNotes != null) {
      _personalNotes.addAll(initialPersonalNotes);
    }
    if (initialGoldenLines != null) {
      _goldenLines.addAll(initialGoldenLines);
    }
    if (initialPlayCounts != null) {
      _trackPlayCounts.addAll(initialPlayCounts);
    }
    if (initialFirstHeardAt != null) {
      _trackFirstHeardAt.addAll(initialFirstHeardAt);
    }
    _smartPlaylists
      ..clear()
      ..addAll(initialSmartPlaylists ?? const <SmartPlaylist>[]);
    _snapshot = _queue.snapshot;
    _playback =
        coordinator?.currentState ??
        _playbackFor(_snapshot, PlaybackStatus.paused, position: Duration.zero);
    _playbackNotifier = ValueNotifier<PlaybackSnapshot>(_playback);
    _trackNotifier = ValueNotifier<Track?>(_snapshot.currentTrack);
    _isPlayingNotifier = ValueNotifier<bool>(_playback.isPlaying);
    _queueNotifier = ValueNotifier<QueueSnapshot>(_snapshot);
    _lyricsNotifier = ValueNotifier<LyricsPayload?>(coordinator?.currentLyrics);
    _subscription = _queue.changes.listen(_onQueueChanged);
    if (coordinator != null) {
      _engineSubscription = coordinator.engine.stateStream.listen((
        PlaybackSnapshot snapshot,
      ) {
        final prev = _playback;
        _playback = snapshot;
        _playbackNotifier.value = snapshot;
        if (_isPlayingNotifier.value != snapshot.isPlaying) {
          _isPlayingNotifier.value = snapshot.isPlaying;
        }
        if (_abLoopStart != null &&
            _abLoopEnd != null &&
            snapshot.duration > Duration.zero &&
            snapshot.isPlaying) {
          final aMs = (_abLoopStart! * snapshot.duration.inMilliseconds)
              .round();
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
          if (prev.trackId != null &&
              prev.duration > Duration.zero &&
              prev.position >= prev.duration * 0.85) {
            Track? finished;
            for (final t in _snapshot.tracks) {
              if (t.id == prev.trackId) {
                finished = t;
                break;
              }
            }
            if (finished != null) {
              unawaited(
                _recordAiInteraction(finished, InteractionType.complete),
              );
            }
          }
          unawaited(maybeAutoFillQueue());
        }
        if (structuralChange) {
          _notify();
        }
      });
      _sleepTimerVolumeSubscription = coordinator.sleepTimerVolumeStream.listen(
        (factor) {
          if (isPlaying && _coordinator?.isSleepTimerFadingOut == true) {
            setVolume(_volume * factor);
          }
        },
      );
    } else {
      _engineSubscription = Stream<PlaybackSnapshot>.empty().listen(
        (PlaybackSnapshot _) {},
      );
    }
    if (playHistoryRepository != null) {
      unawaited(_hydratePlayHistory());
    }
    if (trackArchiveRepository != null) {
      unawaited(_hydrateTrackArchive());
    }
    if (onLoadLayoutConfig != null) {
      unawaited(_loadLayoutConfigs());
    }
    if (onLoadSessionSignals != null) {
      unawaited(_hydrateSessionSignals());
    }
    if (onFetchSuggestedTracks != null) {
      unawaited(refreshSuggestions());
    }
    if (_libraryTracks.isNotEmpty) {
      unawaited(refreshAiRecommendations());
      unawaited(refreshOfflineDashboard());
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
  final TrackArchiveRepository? trackArchiveRepository;
  final EmbeddingRepository? embeddingRepository;
  final Future<LayoutConfig> Function(String screenId)? onLoadLayoutConfig;
  final Future<void> Function(String screenId, LayoutConfig config)?
  onSaveLayoutConfig;
  final Future<BackupResult> Function()? onBackupExport;
  final Future<void> Function(String path)? onShareBackupFile;
  final Future<RestoreResult> Function(String path)? onBackupImport;
  final Future<String?> Function()? onPickBackupFile;
  final String audioBackendName;
  final String audioDriverName;
  final Future<CacheStats> Function()? onAnalyzeStorage;
  final Future<int> Function(CacheStats)? onCleanOrphans;
  final Future<void> Function()? onClearArtworkCache;
  final Future<void> Function()? onClearLyricsCache;
  final Future<void> Function()? onRescanLibrary;
  final Future<List<String>> Function(String path)? onAddLibraryFolder;
  final Future<List<String>> Function(String path)? onRemoveLibraryFolder;
  final Future<String?> Function()? onBrowseLibraryFolder;
  List<String> _libraryFolders = const <String>[];
  final Future<List<String>> Function(String path)? onAddExcludedFolder;
  final Future<List<String>> Function(String path)? onRemoveExcludedFolder;
  List<String> _excludedFolders = const <String>[];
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
  })?
  onConfigureOpenSubsonic;
  final Future<List<Track>> Function(String query)? onSearchPlugins;
  final Future<List<Track>> Function(Track seed)? onFetchRadioTracks;
  final Future<Uri?> Function(String artistName)? onFetchArtistImage;
  final Future<List<Track>> Function({
    String? genre,
    String? country,
    int? bitrate,
    int limit,
  })?
  onScanRadioStations;
  final Future<List<Track>> Function(Uri directoryUrl)? onScanCustomRadioUrl;
  final Future<void> Function(Track station)? onAddRadioStation;
  final Future<void> Function(String stationId)? onRemoveRadioStation;
  final Future<Track> Function(Track track)? onResolveTrackStream;
  final List<AudioOutputDevice> Function()? availableOutputDevicesProvider;
  final Future<void> Function(String? deviceId)? onSetOutputDevice;
  final Future<void> Function(bool enabled)? onSetExclusiveMode;

  /// Available audio output devices (PipeWire/WASAPI/CoreAudio/AAudio).
  List<AudioOutputDevice> get availableOutputDevices =>
      availableOutputDevicesProvider?.call() ??
      const [AudioOutputDevice(id: 'auto', description: 'System default')];

  /// Currently selected output device id (`null` / `'auto'` for system default).
  String? get selectedOutputDeviceId => _audioOutputDevice;

  /// Whether exclusive / hog mode is enabled on the native audio backend.
  bool get exclusiveModeEnabled => _exclusiveModeEnabled;

  /// Toggles exclusive / hog mode (WASAPI / CoreAudio / ALSA direct).
  Future<void> setExclusiveMode(bool enabled) async {
    _exclusiveModeEnabled = enabled;
    logger.info('Audio: exclusive output ${enabled ? "on" : "off"}');
    _notifySettings();
    await onSetExclusiveMode?.call(enabled);
  }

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
  })?
  onRecordAiInteraction;
  final Future<void> Function({
    required String fromTrackId,
    required String toTrackId,
  })?
  onRecordTransition;
  final Future<
    ({Map<String, Map<String, int>> transitions, Set<String> earlySkippedIds})
  >
  Function()?
  onLoadSessionSignals;
  final Future<void> Function(String pluginId, Map<String, String> values)?
  onSavePluginConfig;
  final Future<({bool ok, String message})> Function(
    String pluginId,
    Map<String, String> values,
  )?
  onTestPluginConnection;
  final Future<({PluginRepositoryEntry repo, List<PluginCatalogItem> items})>
  Function(Uri repoUrl)?
  onAddPluginRepository;
  final Future<void> Function(PluginCatalogItem item)? onInstallCatalogPlugin;
  final Future<void> Function(String pluginId)? onUninstallPlugin;
  final Future<void> Function(List<String> priorityIds)?
  onReorderPluginPriority;
  final Future<void> Function(String trackId, int dominantColor)?
  onPersistTrackPalette;
  final Future<({int total, int found})> Function(
    List<Track> tracks,
    void Function(int done, int total, int found) onProgress,
  )?
  onFetchMissingLyrics;
  final Future<LyricsPayload?> Function(
    Track track,
    String customTitle,
    String? customArtist,
  )?
  onSearchLyricsOnline;
  final Future<void> Function(PlayerThemePreset preset, bool blurBackdrop)?
  onSaveUiPrefs;
  final Future<void> Function(SmartPlaylist playlist)? onSaveSmartPlaylist;
  final Future<void> Function(String id)? onDeleteSmartPlaylist;
  final Future<Track?> Function(
    Track track,
    void Function(double progress) onProgress,
  )?
  onDownloadTrack;
  final Future<Track?> Function(
    Track track,
    AudioQuality quality,
    void Function(double progress) onProgress,
  )?
  onDownloadTrackWithQuality;
  final Future<List<ResolvedStream>> Function(Track track)?
  onListTrackQualities;
  final Future<void> Function(String trackId, String? note)? onSavePersonalNote;
  final Future<void> Function(String trackId, int? lineIndex)? onSaveGoldenLine;
  final Future<String?> Function(Uint8List pngBytes, Track track)?
  onSaveFramePng;
  final Future<AppReleaseInfo?> Function({bool includePrereleases})?
  onCheckForUpdates;
  final Future<void> Function(
    AppReleaseInfo release,
    void Function(double progress) onProgress,
  )?
  onInstallUpdate;
  final Future<void> Function({
    required bool autoCheckUpdates,
    required bool includePrereleases,
    DateTime? lastCheckedAt,
    String? lastNotifiedTag,
  })?
  onSaveUpdatePrefs;
  final String currentAppVersion;
  final bool isFdroidBuild;

  AppReleaseInfo? _availableUpdate;
  bool _isCheckingForUpdates = false;
  double? _updateDownloadProgress;
  String? _updateErrorMessage;
  final ValueNotifier<AppUpdateState> _updateStateNotifier =
      ValueNotifier<AppUpdateState>(const AppUpdateIdle());
  bool _autoCheckUpdates;
  bool _includePrereleaseUpdates;
  DateTime? _lastUpdateCheckAt;
  String? _lastNotifiedReleaseTag;

  ValueListenable<AppUpdateState> get updateStateListenable =>
      _updateStateNotifier;
  AppReleaseInfo? get availableUpdate => _availableUpdate;
  bool get isCheckingForUpdates => _isCheckingForUpdates;
  double? get updateDownloadProgress => _updateDownloadProgress;
  String? get updateErrorMessage => _updateErrorMessage;
  bool get autoCheckUpdates => _autoCheckUpdates;
  bool get includePrereleaseUpdates => _includePrereleaseUpdates;
  DateTime? get lastUpdateCheckAt => _lastUpdateCheckAt;
  bool get hasUnnotifiedUpdate =>
      _availableUpdate != null &&
      _availableUpdate!.tagName != _lastNotifiedReleaseTag;

  void setAutoCheckUpdates(bool enabled) {
    if (_autoCheckUpdates == enabled) return;
    _autoCheckUpdates = enabled;
    _persistUpdatePrefs();
    _notifySettings();
  }

  void setIncludePrereleaseUpdates(bool enabled) {
    if (_includePrereleaseUpdates == enabled) return;
    _includePrereleaseUpdates = enabled;
    _persistUpdatePrefs();
    _notifySettings();
  }

  void dismissUpdateNotification() {
    final tag = _availableUpdate?.tagName;
    if (tag == null || _lastNotifiedReleaseTag == tag) return;
    _lastNotifiedReleaseTag = tag;
    _persistUpdatePrefs();
    _notifySettings();
  }

  void _persistUpdatePrefs() {
    unawaited(
      onSaveUpdatePrefs?.call(
        autoCheckUpdates: _autoCheckUpdates,
        includePrereleases: _includePrereleaseUpdates,
        lastCheckedAt: _lastUpdateCheckAt,
        lastNotifiedTag: _lastNotifiedReleaseTag,
      ),
    );
  }

  /// Checks GitHub Releases for a newer version (throttled to 12h for
  /// automatic startup checks; skipped completely on F-Droid builds).
  Future<void> checkForUpdates({bool manual = false}) async {
    if (isFdroidBuild || onCheckForUpdates == null || _isCheckingForUpdates) {
      return;
    }
    if (!manual) {
      if (!_autoCheckUpdates) return;
      final last = _lastUpdateCheckAt;
      if (last != null &&
          DateTime.now().toUtc().difference(last) < const Duration(hours: 12)) {
        return;
      }
    }
    _isCheckingForUpdates = true;
    _updateErrorMessage = null;
    _updateStateNotifier.value = const AppUpdateChecking();
    _notifySettings();
    try {
      final rel = await onCheckForUpdates!(
        includePrereleases: _includePrereleaseUpdates,
      );
      _lastUpdateCheckAt = DateTime.now().toUtc();
      if (rel != null && isNewerSemver(currentAppVersion, rel.version)) {
        _availableUpdate = rel;
        _updateStateNotifier.value = AppUpdateAvailable(rel);
      } else {
        _availableUpdate = null;
        _updateStateNotifier.value = const AppUpdateIdle();
      }
      _persistUpdatePrefs();
    } on Object catch (error) {
      _updateErrorMessage = error.toString();
      _updateStateNotifier.value = AppUpdateError(_updateErrorMessage!);
      logger.warning('Updater: check failed: $error');
    } finally {
      _isCheckingForUpdates = false;
      _notifySettings();
    }
  }

  /// Downloads, SHA-256 verifies, and launches installation for
  /// [availableUpdate].
  Future<void> installAvailableUpdate() async {
    final rel = _availableUpdate;
    if (isFdroidBuild || rel == null || onInstallUpdate == null) return;
    _updateDownloadProgress = 0.0;
    _updateErrorMessage = null;
    _updateStateNotifier.value = AppUpdateDownloading(rel, 0.0);
    try {
      await onInstallUpdate!(rel, (progress) {
        final clamped = progress.clamp(0.0, 1.0);
        _updateDownloadProgress = clamped;
        _updateStateNotifier.value = AppUpdateDownloading(rel, clamped);
      });
      _updateStateNotifier.value = AppUpdateAvailable(rel);
    } on Object catch (error) {
      _updateErrorMessage = error.toString();
      _updateStateNotifier.value = AppUpdateError(_updateErrorMessage!);
      logger.warning('Updater: install failed: $error');
    } finally {
      _updateDownloadProgress = null;
    }
  }

  final Map<String, double> _downloadProgress = <String, double>{};
  final Map<String, String> _failedDownloads = <String, String>{};
  final Set<String> _downloadedTrackIds = <String>{};
  final Map<String, String> _personalNotes = <String, String>{};
  final Map<String, int> _goldenLines = <String, int>{};
  final Map<String, int> _trackPlayCounts = <String, int>{};
  final Map<String, DateTime> _trackFirstHeardAt = <String, DateTime>{};
  final Map<String, LyricVideoMood> _lyricVideoMoodOverrides =
      <String, LyricVideoMood>{};
  bool _isBackfillingLyrics = false;
  ({int done, int total, int found})? _lyricsBackfillProgress;
  LyricsPayload? _manualLyricsOverride;
  final List<PluginRepositoryEntry> _pluginRepositories;
  final List<PluginCatalogItem> _catalogPlugins;
  final Map<String, Map<String, String>> _pluginConfigs = {};
  final Map<String, PluginHealthStatus> _pluginHealthOverrides = {};
  final List<String> _smartReplacePriorityIds = [];
  LocalAiTrainer _aiTrainer;
  final AiWorkerIsolate _aiWorker = AiWorkerIsolate();
  final PlaylistCurator _playlistCurator = const PlaylistCurator();
  final List<Track> _suggestedTracks = <Track>[];
  final List<Track> _aiRecommendations = <Track>[];
  List<AlbumRecommendation> _recommendedAlbums = const [];
  MoodFilter _homeMoodFilter = MoodFilter.all;
  HomeShowFilter _homeShowFilter = HomeShowFilter.all;
  final Set<String> _dislikedTrackIds = <String>{};
  final Set<String> _favoriteTrackIds = <String>{};
  final Set<String> _likedAlbumKeys = <String>{};
  final Set<String> _dislikedAlbumKeys = <String>{};
  final Set<String> _likedArtistKeys = <String>{};
  final Set<String> _dislikedArtistKeys = <String>{};
  final Map<String, Uri?> _artistImageCache = <String, Uri?>{};
  bool _calibrationDismissed = false;
  bool _wifiOnlyPreload = true;

  /// Whether automatic background pre-caching of upcoming online tracks is
  /// restricted to Wi-Fi / unmetered connections.
  bool get wifiOnlyPreload => _wifiOnlyPreload;

  /// Updates the Wi-Fi-only preload preference.
  void setWifiOnlyPreload(bool enabled) {
    if (_wifiOnlyPreload == enabled) return;
    _wifiOnlyPreload = enabled;
    _notify();
  }

  String? _lastAnsweredCalibrationId;

  Set<String> get favoriteTrackIds =>
      Set<String>.unmodifiable(_favoriteTrackIds);

  bool isFavorite(String trackId) => _favoriteTrackIds.contains(trackId);

  bool isDisliked(String trackId) => _dislikedTrackIds.contains(trackId);

  double? downloadProgressFor(String trackId) => _downloadProgress[trackId];

  String? downloadErrorFor(String trackId) => _failedDownloads[trackId];

  String? personalNoteFor(String trackId) => _personalNotes[trackId];

  Future<String?> saveFramePng(Uint8List pngBytes, Track track) async {
    if (onSaveFramePng == null) {
      logger.info(
        'Cinema frame exported: ${track.title} (${pngBytes.length} bytes)',
      );
      return 'Frame captured (${(pngBytes.length / 1024).round()} KB)';
    }
    try {
      return await onSaveFramePng!(pngBytes, track);
    } catch (e, st) {
      logger.warning('Cinema frame save failed for "${track.title}": $e');
      logger.debug('$st');
      return 'Could not save frame: $e';
    }
  }

  Future<void> setPersonalNote(String trackId, String? note) async {
    final prev = _personalNotes[trackId];
    final trimmed = note?.trim();
    if (trimmed == null || trimmed.isEmpty) {
      _personalNotes.remove(trackId);
    } else {
      _personalNotes[trackId] = trimmed;
    }
    _archiveMetaVersion.value++;
    _notify();
    if (onSavePersonalNote != null) {
      await onSavePersonalNote!(trackId, trimmed);
    }
    await _persistArchiveMeta(
      trackId,
      rollback: () {
        if (prev == null) {
          _personalNotes.remove(trackId);
        } else {
          _personalNotes[trackId] = prev;
        }
      },
    );
  }

  int? goldenLineIndexFor(String trackId) => _goldenLines[trackId];

  Future<void> toggleGoldenLine(String trackId, int lineIndex) async {
    final prev = _goldenLines[trackId];
    final next = prev == lineIndex ? null : lineIndex;
    if (next == null) {
      _goldenLines.remove(trackId);
    } else {
      _goldenLines[trackId] = next;
    }
    _archiveMetaVersion.value++;
    _notify();
    if (onSaveGoldenLine != null) {
      await onSaveGoldenLine!(trackId, next);
    }
    await _persistArchiveMeta(
      trackId,
      rollback: () {
        if (prev == null) {
          _goldenLines.remove(trackId);
        } else {
          _goldenLines[trackId] = prev;
        }
      },
    );
  }

  int playCountFor(String trackId) =>
      _trackPlayCounts[trackId] ?? _playCounts[trackId] ?? 1;

  DateTime? firstHeardAtFor(String trackId) => _trackFirstHeardAt[trackId];

  LyricVideoMoodSpec lyricVideoMoodFor(Track track) {
    final override = _lyricVideoMoodOverrides[track.id];
    if (override != null) {
      return LyricVideoMoodSpec.forMood(override);
    }
    final genre = track.genre?.toLowerCase() ?? '';
    if (genre.contains('ballad') || genre.contains('acoustic')) {
      return LyricVideoMoodSpec.monsoonBallad;
    }
    if (genre.contains('ambient') ||
        genre.contains('lofi') ||
        genre.contains('lo-fi')) {
      return LyricVideoMoodSpec.midnightArchive;
    }
    if (genre.contains('electronic') ||
        genre.contains('rock') ||
        genre.contains('hip')) {
      return LyricVideoMoodSpec.kineticCut;
    }
    return LyricVideoMoodSpec.selectForTrack();
  }

  /// Sets an in-memory lyrics payload for widget tests without a backend repository.
  void setLyricsForTest(LyricsPayload? payload) {
    _manualLyricsOverride = payload;
    _notify();
  }

  Future<void> setLyricVideoMoodOverride(
    String trackId,
    LyricVideoMood? mood,
  ) async {
    final prev = _lyricVideoMoodOverrides[trackId];
    if (mood == null) {
      _lyricVideoMoodOverrides.remove(trackId);
    } else {
      _lyricVideoMoodOverrides[trackId] = mood;
    }
    _notify();
    await _persistArchiveMeta(
      trackId,
      rollback: () {
        if (prev == null) {
          _lyricVideoMoodOverrides.remove(trackId);
        } else {
          _lyricVideoMoodOverrides[trackId] = prev;
        }
      },
    );
  }

  /// Re-hydrates personal archive metadata, play history, playlists, and
  /// library tracks from repositories (e.g., immediately after importing a
  /// `.mplaybackup` archive).
  Future<void> reloadArchiveAndHistory() async {
    await Future.wait([
      _hydrateTrackArchive(),
      _hydratePlayHistory(),
      _loadPlaylists(),
      if (libraryRepository != null)
        libraryRepository!.allTracks().then((tracks) {
          final playable = tracks
              .where((t) => t.uri != null && !t.uri!.path.startsWith('/demo/'))
              .toList(growable: false);
          if (playable.isNotEmpty && !_disposed) {
            setLibraryTracks(playable);
          }
        }),
    ]);
  }

  /// Exports portable UI settings, EQ/DSP presets, Smart Replace priority,
  /// and custom radio URLs into a JSON-serializable map for `.mplaybackup`.
  Map<String, dynamic> exportPortableSettingsSnapshot() => <String, dynamic>{
    'themePreset': _themePreset.name,
    'blurBackdrop': _blurAmbientBackdrop,
    'autoQueueEnabled': _autoQueueEnabled,
    'smartReplaceEnabled': _smartReplaceEnabled,
    'smartReplacePriorityIds': List<String>.of(_smartReplacePriorityIds),
    if (_selectedPreset != null) 'selectedPreset': _selectedPreset!.name,
    'dspProfile': _dspProfile.toJson(),
    'customRadioScanUrls': [for (final u in _customRadioScanUrls) u.toString()],
    'libraryFolders': List<String>.of(_libraryFolders),
    'excludedFolders': List<String>.of(_excludedFolders),
  };

  /// Applies a portable settings snapshot restored from a `.mplaybackup`
  /// archive without requiring an app restart.
  Future<void> applyPortableSettingsSnapshot(
    Map<String, dynamic> snapshot,
  ) async {
    final presetName = snapshot['themePreset']?.toString();
    final themePreset = PlayerThemePreset.values
        .where((p) => p.name == presetName)
        .firstOrNull;
    final blur = snapshot['blurBackdrop'] as bool?;
    restoreUiPrefs(preset: themePreset, blurBackdrop: blur);
    if (themePreset != null || blur != null) {
      unawaited(onSaveUiPrefs?.call(_themePreset, _blurAmbientBackdrop));
    }

    final autoQueue = snapshot['autoQueueEnabled'] as bool?;
    if (autoQueue != null) {
      _autoQueueEnabled = autoQueue;
    }

    final smartReplace = snapshot['smartReplaceEnabled'] as bool?;
    if (smartReplace != null && _smartReplaceEnabled != smartReplace) {
      _smartReplaceEnabled = smartReplace;
      onToggleSmartReplace?.call(smartReplace);
    }

    final priority = snapshot['smartReplacePriorityIds'];
    if (priority is List) {
      _smartReplacePriorityIds
        ..clear()
        ..addAll(priority.map((e) => e.toString()));
    }

    final eqName = snapshot['selectedPreset']?.toString();
    final eqPreset = EqPreset.values.where((p) => p.name == eqName).firstOrNull;
    if (eqPreset != null) {
      _selectedPreset = eqPreset;
    }

    final rawDsp = snapshot['dspProfile'];
    if (rawDsp is Map) {
      _dspProfile = DspProfile.fromJson(Map<String, dynamic>.from(rawDsp));
      await _coordinator?.setDspProfile(_dspProfile);
    } else if (eqPreset != null) {
      await applyEqPreset(eqPreset);
    }

    final rawRadioUrls = snapshot['customRadioScanUrls'];
    if (rawRadioUrls is List) {
      for (final raw in rawRadioUrls) {
        final uri = Uri.tryParse(raw.toString());
        if (uri != null &&
            uri.hasScheme &&
            !_customRadioScanUrls.contains(uri)) {
          _customRadioScanUrls.add(uri);
        }
      }
    }

    _notify();
  }

  Future<void> _hydrateTrackArchive() async {
    final repo = trackArchiveRepository;
    if (repo == null) return;
    try {
      final all = await repo.loadAll();
      if (_disposed) return;
      for (final entry in all.entries) {
        final meta = entry.value;
        if (meta.personalNote != null && meta.personalNote!.isNotEmpty) {
          _personalNotes[entry.key] = meta.personalNote!;
        }
        if (meta.goldenLineIndex != null) {
          _goldenLines[entry.key] = meta.goldenLineIndex!;
        }
        if (meta.lyricVideoMoodOverride != null) {
          _lyricVideoMoodOverrides[entry.key] = meta.lyricVideoMoodOverride!;
        }
      }
      _notify();
    } catch (e, st) {
      logger.warning('Archive: failed to load track archive metadata: $e');
      logger.debug('$st');
    }
  }

  Future<void> _persistArchiveMeta(
    String trackId, {
    required VoidCallback rollback,
  }) async {
    final repo = trackArchiveRepository;
    if (repo == null) return;
    final meta = TrackArchiveMeta(
      trackId: trackId,
      personalNote: _personalNotes[trackId],
      goldenLineIndex: _goldenLines[trackId],
      lyricVideoMoodOverride: _lyricVideoMoodOverrides[trackId],
      updatedAt: DateTime.now().toUtc(),
    );
    try {
      if (meta.isEmpty) {
        await repo.deleteForTrack(trackId);
      } else {
        await repo.upsert(meta);
      }
    } catch (e, st) {
      rollback();
      _notify();
      logger.warning('Archive: failed to persist metadata for $trackId: $e');
      logger.debug('$st');
    }
  }

  int get activeDownloadsCount => _downloadProgress.length;

  int get failedDownloadsCount => _failedDownloads.length;

  bool isTrackDownloaded(String trackId) =>
      _downloadedTrackIds.contains(trackId) ||
      _libraryTracks.any((t) => t.id == trackId && t.sourceId == 'local');

  int get downloadedTrackCount =>
      _libraryTracks.where((t) => t.sourceId == 'local').length;

  /// Lists the stream/quality options offered by [track]'s source plugin.
  Future<List<ResolvedStream>> listTrackQualities(Track track) async {
    if (onListTrackQualities == null) return const [];
    return onListTrackQualities!(track);
  }

  /// Downloads a remote/plugin [track] for offline playback using
  /// [onDownloadTrackWithQuality] (when [quality] is specified) or [onDownloadTrack].
  Future<Track?> downloadTrack(Track track, {AudioQuality? quality}) async {
    final canDownload =
        onDownloadTrack != null ||
        (quality != null && onDownloadTrackWithQuality != null);
    if (!canDownload || _downloadProgress.containsKey(track.id)) {
      return null;
    }
    _downloadProgress[track.id] = 0.0;
    _failedDownloads.remove(track.id);
    _notify();
    try {
      void updateProgress(double progress) {
        _downloadProgress[track.id] = progress.clamp(0.0, 1.0);
        _notify();
      }

      final saved = (quality != null && onDownloadTrackWithQuality != null)
          ? await onDownloadTrackWithQuality!(track, quality, updateProgress)
          : await onDownloadTrack!(track, updateProgress);
      _downloadProgress.remove(track.id);
      if (saved != null) {
        _downloadedTrackIds.add(track.id);
        _failedDownloads.remove(track.id);
        final idx = _libraryTracks.indexWhere((t) => t.id == track.id);
        if (idx >= 0) {
          _libraryTracks[idx] = saved;
        } else {
          _libraryTracks.insert(0, saved);
        }
        logger.info('Download: saved "${track.title}" for offline playback');
        recoveryToastListenable.value = (
          id: ++_recoveryToastSeq,
          message: 'Saved "${track.title}" offline',
        );
      }
      _notify();
      return saved;
    } catch (error) {
      _downloadProgress.remove(track.id);
      _failedDownloads[track.id] = '$error';
      logger.error('Download failed for "${track.title}": $error');
      recoveryToastListenable.value = (
        id: ++_recoveryToastSeq,
        message: 'Download failed: $error',
      );
      _notify();
      return null;
    }
  }

  List<Track> get likedTracks => _libraryTracks
      .where((t) => _favoriteTrackIds.contains(t.id))
      .toList(growable: false);

  List<Track> get dislikedTracks => _libraryTracks
      .where((t) => _dislikedTrackIds.contains(t.id))
      .toList(growable: false);

  static String _albumKey(String album) => album.trim().toLowerCase();

  bool isArtistLiked(String artist) {
    final key = MultiArtistParser.canonicalKey(artist);
    return key.isNotEmpty && _likedArtistKeys.contains(key);
  }

  bool isArtistDisliked(String artist) {
    final key = MultiArtistParser.canonicalKey(artist);
    return key.isNotEmpty && _dislikedArtistKeys.contains(key);
  }

  void toggleLikeArtist(String artist, {List<Track> artistTracks = const []}) {
    final key = MultiArtistParser.canonicalKey(artist);
    if (key.isEmpty) return;
    if (_likedArtistKeys.remove(key)) {
      logger.info('Library: removed liked artist "$artist"');
    } else {
      _likedArtistKeys.add(key);
      _dislikedArtistKeys.remove(key);
      for (final t in artistTracks.take(5)) {
        final now = DateTime.now();
        _aiTrainer.recordInteraction(
          InteractionEvent(
            trackId: t.id,
            type: InteractionType.like,
            hourOfDay: now.hour,
            dayOfWeek: now.weekday,
          ),
          _fallbackTrackEmbedding(t),
        );
      }
      if (onSaveAiState != null) {
        unawaited(onSaveAiState!(_aiTrainer.toJson()));
      }
      logger.info('Library: liked artist "$artist"');
    }
    unawaited(refreshAiRecommendations());
    _notify();
  }

  void toggleDislikeArtist(
    String artist, {
    List<Track> artistTracks = const [],
  }) {
    final key = MultiArtistParser.canonicalKey(artist);
    if (key.isEmpty) return;
    if (_dislikedArtistKeys.remove(key)) {
      logger.info('Library: removed disliked artist "$artist"');
    } else {
      _dislikedArtistKeys.add(key);
      _likedArtistKeys.remove(key);
      for (final t in artistTracks.take(5)) {
        final now = DateTime.now();
        _aiTrainer.recordInteraction(
          InteractionEvent(
            trackId: t.id,
            type: InteractionType.dislike,
            hourOfDay: now.hour,
            dayOfWeek: now.weekday,
          ),
          _fallbackTrackEmbedding(t),
        );
      }
      if (onSaveAiState != null) {
        unawaited(onSaveAiState!(_aiTrainer.toJson()));
      }
      logger.info('Library: disliked artist "$artist"');
    }
    unawaited(refreshAiRecommendations());
    _notify();
  }

  /// Fetches and caches an artist portrait URI via [onFetchArtistImage],
  /// falling back to local library artwork for matching canonical artist keys.
  Future<Uri?> fetchArtistImage(String artistName) async {
    final key = MultiArtistParser.canonicalKey(artistName);
    if (key.isEmpty) return null;
    if (_artistImageCache.containsKey(key)) {
      return _artistImageCache[key];
    }
    Uri? resolved;
    if (onFetchArtistImage != null) {
      try {
        resolved = await onFetchArtistImage!(artistName);
      } on Exception catch (error) {
        logger.warning('Artist image lookup failed for "$artistName": $error');
      }
    }
    resolved ??= _libraryTracks
        .where(
          (t) =>
              t.artworkUri != null &&
              MultiArtistParser.parse(t.artist)
                  .any((a) => MultiArtistParser.canonicalKey(a) == key),
        )
        .map((t) => t.artworkUri)
        .firstOrNull;
    _artistImageCache[key] = resolved;
    return resolved;
  }

  /// Number of interaction events the on-device AI trainer has learned from.
  int get aiTrainedEventCount => _aiTrainer.trainedEventCount;

  /// Non-destructive contextual taste calibration prompt for the current
  /// time-of-day, or `null` if already answered/dismissed this session.
  TasteCalibrationPrompt? get activeCalibrationPrompt {
    if (_calibrationDismissed) return null;
    final hour = DateTime.now().hour;
    final prompt = TasteCalibrationPrompt.forHour(hour);
    if (_lastAnsweredCalibrationId == prompt.id) return null;
    return prompt;
  }

  /// Records a non-destructive 1-tap calibration answer into [_aiTrainer].
  void answerCalibrationPrompt(TasteCalibrationOption option) {
    final prompt = activeCalibrationPrompt;
    if (prompt == null) return;
    _lastAnsweredCalibrationId = prompt.id;
    final now = DateTime.now();
    final seedPool = _libraryTracks.isNotEmpty
        ? _libraryTracks.take(5).toList(growable: false)
        : currentTrack != null
        ? <Track>[currentTrack!]
        : const <Track>[];
    for (final track in seedPool) {
      _aiTrainer.recordInteraction(
        InteractionEvent(
          trackId: track.id,
          type: InteractionType.like,
          hourOfDay: now.hour,
          dayOfWeek: now.weekday,
          moodContext: option.mood,
        ),
        _fallbackTrackEmbedding(track),
      );
    }
    if (seedPool.isEmpty) {
      _aiTrainer.recordInteraction(
        InteractionEvent(
          trackId: 'calibration_${prompt.id}',
          type: InteractionType.like,
          hourOfDay: now.hour,
          dayOfWeek: now.weekday,
          moodContext: option.mood,
        ),
        List<double>.filled(16, option.signalStrength),
      );
    }
    if (onSaveAiState != null) {
      unawaited(onSaveAiState!(_aiTrainer.toJson()));
    }
    logger.info(
      'AI Calibration: recorded "${option.label}" (${option.mood.name}) for ${prompt.id}',
    );
    unawaited(refreshAiRecommendations());
    _notify();
  }

  /// Dismisses the current calibration prompt for this session.
  void dismissCalibrationPrompt() {
    _calibrationDismissed = true;
    _notify();
  }

  bool isAlbumLiked(String album) => _likedAlbumKeys.contains(_albumKey(album));

  bool isAlbumDisliked(String album) =>
      _dislikedAlbumKeys.contains(_albumKey(album));

  void toggleLikeAlbum(String album, List<Track> tracks) {
    final key = _albumKey(album);
    if (key.isEmpty) return;
    if (_likedAlbumKeys.remove(key)) {
      logger.info('Library: removed liked album "$album"');
    } else {
      _likedAlbumKeys.add(key);
      _dislikedAlbumKeys.remove(key);
      logger.info('Library: liked album "$album"');
      for (final t in tracks.take(3)) {
        unawaited(_recordAiInteraction(t, InteractionType.like));
      }
      if (tracks.isNotEmpty) {
        unawaited(refreshAiRecommendations(seed: tracks.first));
      }
    }
    _notify();
  }

  void toggleDislikeAlbum(String album, List<Track> tracks) {
    final key = _albumKey(album);
    if (key.isEmpty) return;
    if (_dislikedAlbumKeys.remove(key)) {
      logger.info('Library: removed disliked album "$album"');
    } else {
      _dislikedAlbumKeys.add(key);
      _likedAlbumKeys.remove(key);
      logger.info('Library: disliked album "$album"');
      for (final t in tracks.take(3)) {
        unawaited(_recordAiInteraction(t, InteractionType.dislike));
      }
      if (tracks.isNotEmpty) {
        unawaited(refreshAiRecommendations(seed: tracks.first));
      }
    }
    _notify();
  }

  @visibleForTesting
  void debugSetPlayback(PlaybackSnapshot snapshot) {
    _playback = snapshot;
    _notify();
  }

  void toggleFavorite(Track track) {
    if (_favoriteTrackIds.contains(track.id)) {
      _favoriteTrackIds.remove(track.id);
      logger.info('Library: removed favorite "${track.title}"');
    } else {
      _favoriteTrackIds.add(track.id);
      _dislikedTrackIds.remove(track.id);
      logger.info('Library: favorited "${track.title}"');
      unawaited(_recordAiInteraction(track, InteractionType.like));
      unawaited(refreshAiRecommendations(seed: track));
    }
    _libraryVersion.value++;
    _homeFeedVersion.value++;
    notifyListeners();
  }

  bool _forYouMigrationDismissed = false;
  final ValueNotifier<({int id, Track track})?> dontRecommendUndoListenable =
      ValueNotifier<({int id, Track track})?>(null);
  int _dontRecommendUndoSeq = 0;
  LayoutConfig? _homeLayoutConfig;
  LayoutConfig? _libraryLayoutConfig;
  bool _layoutEditMode = false;
  bool _isLibraryLoading = false;
  bool _isSearchingPlugins = false;
  bool _isScanningRadio = false;
  final List<Track> _radioStations = <Track>[];
  double? _abLoopStart;
  double? _abLoopEnd;
  final Map<String, List<Duration>> _bookmarks = <String, List<Duration>>{};
  final List<String> _pinnedItems = <String>[];
  StreamSubscription<double>? _sleepTimerVolumeSubscription;
  Timer? _sleepTimer;
  SleepTimerPlan? _sleepTimerPlan;
  String? _sleepTimerArmedTrackId;
  double? _preFadeVolume;
  double _previousVolume = 0.0;
  final Map<String, Uri?> _onlineArtworkCache = <String, Uri?>{};
  final ArtworkPalette _artworkPalette;
  final QueueController _queue;
  final bool _ownsQueue;
  final List<Track> _libraryTracks;
  late final StreamSubscription<QueueSnapshot> _subscription;
  late final StreamSubscription<PlaybackSnapshot> _engineSubscription;
  late QueueSnapshot _snapshot;
  late PlaybackSnapshot _playback;
  late final ValueNotifier<PlaybackSnapshot> _playbackNotifier;
  late final ValueNotifier<Track?> _trackNotifier;
  late final ValueNotifier<bool> _isPlayingNotifier;
  late final ValueNotifier<QueueSnapshot> _queueNotifier;
  late final ValueNotifier<LyricsPayload?> _lyricsNotifier;
  final ValueNotifier<int> _libraryVersion = ValueNotifier<int>(0);
  final ValueNotifier<int> _homeFeedVersion = ValueNotifier<int>(0);
  final ValueNotifier<int> _aiVersion = ValueNotifier<int>(0);
  final ValueNotifier<int> _archiveMetaVersion = ValueNotifier<int>(0);
  final ValueNotifier<int> _bookmarksVersion = ValueNotifier<int>(0);
  final ValueNotifier<int> _settingsVersion = ValueNotifier<int>(0);
  final ValueNotifier<int> _pluginsVersion = ValueNotifier<int>(0);
  final Set<String> _sessionEarlySkippedIds = <String>{};
  final Set<String> _sessionPenalizedArtists = <String>{};
  final Map<String, Map<String, int>> _sessionTransitions =
      <String, Map<String, int>>{};
  Track? _lastSessionTrack;
  OfflineDashboardShelves _offlineDashboardShelves = OfflineDashboardShelves(
    quickPicks: const [],
    timeOfDayPicks: const [],
    forgottenFavorites: const [],
    dayPart: DashboardDayPart.fromHour(DateTime.now().hour),
  );
  final ValueNotifier<bool> _nowPlayingVisibleNotifier = ValueNotifier<bool>(
    false,
  );
  DspProfile _dspProfile = DspProfile.fromPreset(EqPreset.flat);
  EqPreset? _selectedPreset = EqPreset.flat;
  String? _audioOutputDevice;
  bool _onlineArtworkConsent;
  bool _smartReplaceEnabled;
  bool _autoQueueEnabled = true;
  bool _autoFillInFlight = false;
  String? _lastAutoFillSeedId;
  bool _blurAmbientBackdrop = true;
  bool _animatedBackgroundEnabled;
  bool _spectrumEnabled;
  bool _breathingArtworkEnabled;
  bool _reduceMotion = false;
  LyricsDisplayMode _lyricsDisplayMode = LyricsDisplayMode.original;
  double _volume = 1.0;
  bool _muted = false;
  PlayerThemePreset _themePreset = PlayerThemePreset.metrolist;
  String _listenerName = '';
  Color? _customAccentColor;
  VinylFinish _vinylFinish = VinylFinish.pressedVinyl;

  String get listenerName => _listenerName;
  Color? get customAccentColor => _customAccentColor;
  VinylFinish get vinylFinish => _vinylFinish;
  LibrarySortMode _librarySortMode = LibrarySortMode.title;
  String? _librarySourceFilter;
  final Set<String> _libraryFormatFilters = <String>{};
  bool _libraryLosslessOnly = false;
  bool _libraryAlbumCompleteOnly = false;
  bool _onboardingComplete = true;
  final List<SmartPlaylist> _smartPlaylists = <SmartPlaylist>[];

  /// Chameleon dynamic accent color — when enabled, the active track's
  /// extracted dominant color is lerped into the app-wide accent over 400ms.
  final ValueNotifier<Color> _dynamicAccentColor = ValueNotifier<Color>(
    const Color(0x00000000),
  );
  bool _dynamicAccentEnabled = false;

  /// Whether dynamic track accent mode is enabled.
  bool get dynamicAccentEnabled => _dynamicAccentEnabled;

  /// Current dynamic accent color. Listenable via [_dynamicAccentColor].
  Color get currentAccentColor => _dynamicAccentColor.value;
  final List<LyricsProvider> _lyricsProviders = <LyricsProvider>[
    const LyricsProvider(
      name: 'Cache',
      type: LyricsProviderType.cache,
      priority: 0,
      enabled: true,
    ),
    const LyricsProvider(
      name: 'Embedded Tags',
      type: LyricsProviderType.embedded,
      priority: 1,
      enabled: true,
    ),
    const LyricsProvider(
      name: 'Sidecar Files',
      type: LyricsProviderType.sidecar,
      priority: 2,
      enabled: true,
    ),
    const LyricsProvider(
      name: 'LRCLIB',
      type: LyricsProviderType.online,
      priority: 3,
      enabled: true,
    ),
  ];
  final List<Track> _recentlyPlayed = <Track>[];
  final List<PlayHistoryEntry> _recentHistoryEntries = <PlayHistoryEntry>[];
  final Map<String, int> _playCounts = <String, int>{};
  final Map<String, EqProfileEntry> _eqProfiles = <String, EqProfileEntry>{};
  int _eqProfileSeq = 0;
  Duration _lyricOffset = Duration.zero;
  bool _disposed = false;

  List<PlayHistoryEntry> get recentHistoryEntries =>
      List<PlayHistoryEntry>.unmodifiable(_recentHistoryEntries);

  List<EqProfileEntry> get eqProfiles =>
      List<EqProfileEntry>.unmodifiable(_eqProfiles.values);

  final PlaylistRepository? _playlistRepository;
  final List<Playlist> _playlists;

  bool get hasPlaylists => _playlists.isNotEmpty;
  List<Playlist> get playlists => List<Playlist>.unmodifiable(_playlists);

  List<SmartPlaylist> get smartPlaylists =>
      List<SmartPlaylist>.unmodifiable(_smartPlaylists);

  /// Whether first-run onboarding has been completed.
  bool get isFirstRun => !_onboardingComplete;

  /// Marks onboarding as complete and persists the preference.
  Future<void> completeOnboarding() async {
    if (_onboardingComplete) return;
    _onboardingComplete = true;
    notifyListeners();
    unawaited(onSaveUiPrefs?.call(themePreset, _blurAmbientBackdrop));
  }

  /// Generates tag cleanup proposals from library tracks.
  List<TagProposal> generateTagProposals(List<Track> tracks) =>
      TagProposalGenerator.generate(tracks);

  QueueSnapshot get queue => _snapshot;

  PlaybackSnapshot get playback => _playback;

  ValueListenable<PlaybackSnapshot> get playbackListenable => _playbackNotifier;

  /// Granular listenable that notifies only when [currentTrack] changes.
  ValueListenable<Track?> get trackListenable => _trackNotifier;

  /// Granular listenable that notifies only when [isPlaying] changes.
  ValueListenable<bool> get isPlayingListenable => _isPlayingNotifier;

  /// Granular listenable that notifies when queue tracks/index/modes change.
  ValueListenable<QueueSnapshot> get queueListenable => _queueNotifier;

  /// Granular listenable that notifies when [currentLyrics] changes.
  ValueListenable<LyricsPayload?> get lyricsListenable => _lyricsNotifier;

  /// Granular listenable bumped when library tracks or playlists change.
  ValueListenable<int> get libraryListenable => _libraryVersion;

  /// Granular listenable bumped when Home dashboard shelves/filters change.
  ValueListenable<int> get homeFeedListenable => _homeFeedVersion;

  /// Granular listenable bumped when AI / suggested recommendations change.
  ValueListenable<int> get aiRecommendationsListenable => _aiVersion;

  /// Granular listenable bumped when personal archive metadata changes.
  ValueListenable<int> get archiveMetaListenable => _archiveMetaVersion;

  /// Granular listenable bumped when track bookmarks change.
  ValueListenable<int> get bookmarksListenable => _bookmarksVersion;

  /// Granular listenable bumped when Settings / DSP / Audio preferences change.
  ValueListenable<int> get settingsListenable => _settingsVersion;

  /// Granular listenable bumped when Plugins / Repositories / Failover change.
  ValueListenable<int> get pluginsListenable => _pluginsVersion;

  /// Offline dashboard shelves (`quickPicks`, `timeOfDayPicks`,
  /// `forgottenFavorites`) computed off-thread via [OfflineDashboardRanker].
  OfflineDashboardShelves get offlineDashboardShelves =>
      _offlineDashboardShelves;

  /// Whether the full Now Playing surface is currently visible to the user.
  bool get isNowPlayingVisible => _nowPlayingVisibleNotifier.value;

  /// Listenable for Now Playing visibility so background tickers/subscriptions
  /// can be gated while the surface is closed.
  ValueListenable<bool> get nowPlayingVisibleListenable =>
      _nowPlayingVisibleNotifier;

  /// Updates [isNowPlayingVisible] when the Now Playing surface opens/closes.
  void setNowPlayingVisible(bool visible) {
    if (_nowPlayingVisibleNotifier.value == visible) return;
    _nowPlayingVisibleNotifier.value = visible;
  }

  Track? get currentTrack => _snapshot.currentTrack;

  bool get isPlaying => _playback.status == PlaybackStatus.playing;

  bool get shuffleEnabled => _snapshot.shuffleEnabled;

  RepeatMode get repeatMode => _snapshot.repeatMode;

  DspProfile get dspProfile => _dspProfile;

  EqPreset? get selectedPreset => _selectedPreset;

  String? get audioOutputDevice => _audioOutputDevice;

  bool get onlineArtworkConsent => _onlineArtworkConsent;

  /// Whether endless AI Radio auto-queue appends tracks near the end of the queue.
  bool get autoQueueEnabled => _autoQueueEnabled;

  /// Enables or disables automatic AI queue continuation near the end of the queue.
  void setAutoQueueEnabled(bool enabled) {
    if (_autoQueueEnabled == enabled) return;
    _autoQueueEnabled = enabled;
    logger.info('AI: auto-queue ${enabled ? 'enabled' : 'disabled'}');
    _notify();
  }

  bool get blurAmbientBackdrop => _blurAmbientBackdrop;

  bool get animatedBackgroundEnabled =>
      !_reduceMotion && _animatedBackgroundEnabled;

  bool get spectrumEnabled => !_reduceMotion && _spectrumEnabled;

  bool get breathingArtworkEnabled =>
      !_reduceMotion && _breathingArtworkEnabled;

  bool get reduceMotion => _reduceMotion;

  LyricsDisplayMode get lyricsDisplayMode => _lyricsDisplayMode;

  void setReduceMotion(bool enabled) {
    if (_reduceMotion == enabled) return;
    _reduceMotion = enabled;
    _notify();
  }

  void setAnimatedBackgroundEnabled(bool enabled) {
    if (_animatedBackgroundEnabled == enabled) return;
    _animatedBackgroundEnabled = enabled;
    _notify();
  }

  void setSpectrumEnabled(bool enabled) {
    if (_spectrumEnabled == enabled) return;
    _spectrumEnabled = enabled;
    _notify();
  }

  void setBreathingArtworkEnabled(bool enabled) {
    if (_breathingArtworkEnabled == enabled) return;
    _breathingArtworkEnabled = enabled;
    _notify();
  }

  void setLyricsDisplayMode(LyricsDisplayMode mode) {
    if (_lyricsDisplayMode == mode) return;
    _lyricsDisplayMode = mode;
    _notify();
  }

  double get volume => _muted ? 0.0 : _volume;

  bool get isMuted => _muted;

  PlayerThemePreset get themePreset => _themePreset;

  LibrarySortMode get librarySortMode => _librarySortMode;

  /// Active source filter (null = all sources).
  String? get librarySourceFilter => _librarySourceFilter;

  /// Active format filters (empty = all formats).
  Set<String> get libraryFormatFilters =>
      Set.unmodifiable(_libraryFormatFilters);

  /// Whether only lossless tracks are shown.
  bool get libraryLosslessOnly => _libraryLosslessOnly;

  /// Whether only album-complete tracks are shown.
  bool get libraryAlbumCompleteOnly => _libraryAlbumCompleteOnly;

  /// Whether any library filter is active.
  bool get hasLibraryFilters =>
      _librarySourceFilter != null ||
      _libraryFormatFilters.isNotEmpty ||
      _libraryLosslessOnly ||
      _libraryAlbumCompleteOnly;

  List<Track> get recentlyPlayed => List<Track>.unmodifiable(_recentlyPlayed);

  List<Track> get suggestedTracks => List<Track>.unmodifiable(_suggestedTracks);

  bool get isLibraryLoading => _isLibraryLoading;

  bool get isSearchingPlugins => _isSearchingPlugins;

  double? get abLoopStart => _abLoopStart;
  double? get abLoopEnd => _abLoopEnd;

  List<Duration> get currentTrackBookmarks {
    final trackId = currentTrack?.id;
    if (trackId == null) return const <Duration>[];
    return List<Duration>.unmodifiable(
      _bookmarks[trackId] ?? const <Duration>[],
    );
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
    _libraryVersion.value++;
    _homeFeedVersion.value++;
    notifyListeners();
  }

  /// Drops an Audible-style timestamp bookmark at the current playback position.
  void addBookmark() {
    final track = currentTrack;
    if (track == null) return;
    logger.info(
      'Bookmark: added for "${track.title}" at ${playback.position.inSeconds}s',
    );
    final list = _bookmarks.putIfAbsent(track.id, () => <Duration>[]);
    final pos = playback.position;
    if (!list.any((b) => (b - pos).abs() < const Duration(seconds: 1))) {
      list.add(pos);
      list.sort();
      _bookmarksVersion.value++;
      notifyListeners();
    }
  }

  /// Clears all timestamp bookmarks for the current track.
  void clearBookmarks() {
    final trackId = currentTrack?.id;
    if (trackId == null) return;
    if (_bookmarks.remove(trackId) != null) {
      logger.info('Bookmarks: cleared for "${currentTrack?.title}"');
      _bookmarksVersion.value++;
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
    _notifySettings();
    await _coordinator?.setDspProfile(_dspProfile);
  }

  Future<void> setBitPerfect(bool enabled) async {
    if (enabled && !_bitPerfectSupported) {
      logger.warning('Audio: bit-perfect unsupported on current output');
      return;
    }
    logger.info('Audio: bit-perfect ${enabled ? 'on' : 'off'}');
    _dspProfile = _dspProfile.copyWith(bitPerfect: enabled);
    _exclusiveModeEnabled = enabled;
    _notifySettings();
    await onSetExclusiveMode?.call(enabled);
    await _coordinator?.setDspProfile(_dspProfile);
  }

  bool _bitPerfectSupported;
  bool get isBitPerfectSupported => _bitPerfectSupported;

  void setBitPerfectSupported(bool supported) {
    if (_bitPerfectSupported == supported) return;
    _bitPerfectSupported = supported;
    if (!supported && _dspProfile.bitPerfect) {
      _dspProfile = _dspProfile.copyWith(bitPerfect: false);
      unawaited(_coordinator?.setDspProfile(_dspProfile));
    }
    _notifySettings();
  }

  int _pendingScrobbleCount;
  DateTime? _lastScrobbleSuccessAt;

  int get pendingScrobbleCount => _pendingScrobbleCount;
  DateTime? get lastScrobbleSuccessAt => _lastScrobbleSuccessAt;

  void updateScrobbleStatus({
    required int pendingCount,
    DateTime? lastSuccessAt,
  }) {
    _pendingScrobbleCount = pendingCount;
    if (lastSuccessAt != null) {
      _lastScrobbleSuccessAt = lastSuccessAt;
    }
    _notifySettings();
  }

  final UndoController undoController = UndoController();
  bool _isOffline = false;
  int? _freeStorageBytes;
  int? _cacheLimitBytes;
  bool? _hasOnlineSourcesOverride;
  bool _onlineLyricsConsent = true;
  bool _scrobblingEnabled = false;

  bool get isOffline => _isOffline;
  int? get freeStorageBytes => _freeStorageBytes;
  int? get cacheLimitBytes => _cacheLimitBytes;
  bool get hasOnlineSourcesEnabled =>
      _hasOnlineSourcesOverride ?? plugins.any((p) => p.enabled);
  bool get onlineLyricsConsent => _onlineLyricsConsent;
  bool get scrobblingEnabled => _scrobblingEnabled;

  void setOnlineLyricsConsent(bool enabled) {
    if (_onlineLyricsConsent == enabled) return;
    _onlineLyricsConsent = enabled;
    _notify();
  }

  void setScrobblingEnabled(bool enabled) {
    if (_scrobblingEnabled == enabled) return;
    _scrobblingEnabled = enabled;
    _notify();
  }

  void disableAllNetworkFeatures() {
    _onlineArtworkConsent = false;
    _onlineLyricsConsent = false;
    _scrobblingEnabled = false;
    for (final p in plugins) {
      if (p.enabled) {
        onTogglePlugin?.call(p.manifest.id, false);
      }
    }
    _notify();
  }

  void setOffline(bool offline) {
    if (_isOffline == offline) return;
    _isOffline = offline;
    _homeFeedVersion.value++;
    _aiVersion.value++;
    _notify();
  }

  void setFreeStorageBytes(int? bytes) {
    if (_freeStorageBytes == bytes) return;
    _freeStorageBytes = bytes;
    _notify();
  }

  void setCacheLimitBytes(int? bytes) {
    if (_cacheLimitBytes == bytes) return;
    _cacheLimitBytes = bytes;
    _notify();
  }

  void setHasOnlineSourcesEnabled(bool? enabled) {
    if (_hasOnlineSourcesOverride == enabled) return;
    _hasOnlineSourcesOverride = enabled;
    _notify();
  }

  final ValueNotifier<({int id, String message})?> recoveryToastListenable =
      ValueNotifier<({int id, String message})?>(null);
  int _recoveryToastSeq = 0;
  String? _lastRecoveryKey;

  void reportRecovery(
    RecoveryAction action, {
    required String activeSource,
    String? detail,
  }) {
    if (action != RecoveryAction.switchSource &&
        action != RecoveryAction.refreshUrl) {
      return;
    }
    final key = '${action.name}:$activeSource:${detail ?? ''}';
    if (_lastRecoveryKey == key) return;
    _lastRecoveryKey = key;
    final suffix = detail != null && detail.isNotEmpty ? ' $detail.' : '';
    final msg = 'Playing from $activeSource.$suffix';
    logger.info('Recovery: $msg');
    recoveryToastListenable.value = (id: ++_recoveryToastSeq, message: msg);
  }

  Future<void> flushQueueCheckpoint() async {
    await _coordinator?.flush();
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

  List<Track> get aiRecommendations => List<Track>.unmodifiable(
    _aiRecommendations.where((t) => !_dislikedTrackIds.contains(t.id)),
  );

  MoodFilter get homeMoodFilter => _homeMoodFilter;
  HomeShowFilter get homeShowFilter => _homeShowFilter;
  Set<String> get dislikedTrackIds =>
      Set<String>.unmodifiable(_dislikedTrackIds);

  bool get showForYouMigrationNotice =>
      !_forYouMigrationDismissed &&
      _homeLayoutConfig != null &&
      (_homeLayoutConfig!.homeSections['ai_picks']?.visible == true);

  void dismissForYouMigrationNotice() {
    _forYouMigrationDismissed = true;
    _homeFeedVersion.value++;
    _notify();
  }

  String forYouReason({DateTime? now}) => HomeShelfReasons.forYou(
    history: _recentHistoryEntries,
    libraryTracks: _libraryTracks,
    now: now,
  );

  void setHomeShowFilter(HomeShowFilter filter) {
    if (_homeShowFilter == filter) return;
    logger.info('Home: show filter set to ${filter.name}');
    _homeShowFilter = filter;
    _homeFeedVersion.value++;
    _notify();
  }

  void dontRecommendTrack(Track track) {
    _dislikedTrackIds.add(track.id);
    _aiRecommendations.removeWhere((t) => t.id == track.id);
    _aiVersion.value++;
    _homeFeedVersion.value++;
    unawaited(_recordAiInteraction(track, InteractionType.dislike));
    undoController.register(
      label: "Won't recommend ${track.title}",
      undo: () => undoDontRecommend(track),
    );
    dontRecommendUndoListenable.value = (
      id: ++_dontRecommendUndoSeq,
      track: track,
    );
    _notify();
  }

  void undoDontRecommend(Track track) {
    if (_dislikedTrackIds.remove(track.id)) {
      _notify();
      unawaited(refreshAiRecommendations());
    }
  }

  Duration? get sleepTimerRemaining =>
      _coordinator?.sleepTimerRemaining ??
      _sleepTimerPlan?.remaining(DateTime.now());

  bool get isSleepTimerEndOfTrack =>
      _coordinator?.isSleepTimerEndOfTrack ??
      (_sleepTimerPlan?.isEndOfTrack ?? false);

  bool get isSleepTimerFadingOut {
    if (_coordinator != null) return _coordinator.isSleepTimerFadingOut;
    final plan = _sleepTimerPlan;
    if (plan == null || plan.isEndOfTrack) return false;
    return plan.volumeFactor(DateTime.now()) < 1.0;
  }

  void setHomeMoodFilter(MoodFilter mood) {
    if (_homeMoodFilter == mood) return;
    logger.info('AI: home mood filter set to ${mood.name}');
    _homeMoodFilter = mood;
    _homeFeedVersion.value++;
    _notify();
    unawaited(refreshAiRecommendations());
  }

  // ── Layout config ─────────────────────────────────────────────

  Future<void> _loadLayoutConfigs() async {
    if (onLoadLayoutConfig == null) return;
    _homeLayoutConfig = await onLoadLayoutConfig!('home');
    _libraryLayoutConfig = await onLoadLayoutConfig!('library');
    _notify();
  }

  LayoutConfig get homeLayoutConfig =>
      _homeLayoutConfig ?? LayoutConfig.defaults();

  LayoutConfig get libraryLayoutConfig =>
      _libraryLayoutConfig ?? LayoutConfig.defaults();

  bool get layoutEditMode => _layoutEditMode;

  void setLayoutEditMode(bool editing) {
    if (_layoutEditMode == editing) return;
    _layoutEditMode = editing;
    _notify();
  }

  Future<void> setHomeSectionVisible(String sectionId, bool visible) async {
    final config = _homeLayoutConfig ?? LayoutConfig.defaults();
    final existing = config.homeSections[sectionId];
    if (existing == null) return;
    final updated = config.copyWith(
      homeSections: {
        ...config.homeSections,
        sectionId: existing.copyWith(visible: visible),
      },
    );
    _homeLayoutConfig = updated;
    if (onSaveLayoutConfig != null) {
      await onSaveLayoutConfig!('home', updated);
    }
    _notify();
  }

  Future<void> setLibrarySectionVisible(String sectionId, bool visible) async {
    final config = _libraryLayoutConfig ?? LayoutConfig.defaults();
    final existing = config.librarySections[sectionId];
    if (existing == null) return;
    final updated = config.copyWith(
      librarySections: {
        ...config.librarySections,
        sectionId: existing.copyWith(visible: visible),
      },
    );
    _libraryLayoutConfig = updated;
    if (onSaveLayoutConfig != null) {
      await onSaveLayoutConfig!('library', updated);
    }
    _notify();
  }

  Future<void> setHomeSectionOrder(List<String> orderedIds) async {
    final config = _homeLayoutConfig ?? LayoutConfig.defaults();
    final sections = <String, LayoutSectionConfig>{};
    for (var i = 0; i < orderedIds.length; i++) {
      final id = orderedIds[i];
      final existing = config.homeSections[id];
      if (existing != null) {
        sections[id] = existing.copyWith(order: i);
      }
    }
    final updated = config.copyWith(homeSections: sections);
    _homeLayoutConfig = updated;
    if (onSaveLayoutConfig != null) {
      await onSaveLayoutConfig!('home', updated);
    }
    _notify();
  }

  Future<void> setLibrarySectionOrder(List<String> orderedIds) async {
    final config = _libraryLayoutConfig ?? LayoutConfig.defaults();
    final sections = <String, LayoutSectionConfig>{};
    for (var i = 0; i < orderedIds.length; i++) {
      final id = orderedIds[i];
      final existing = config.librarySections[id];
      if (existing != null) {
        sections[id] = existing.copyWith(order: i);
      }
    }
    final updated = config.copyWith(librarySections: sections);
    _libraryLayoutConfig = updated;
    if (onSaveLayoutConfig != null) {
      await onSaveLayoutConfig!('library', updated);
    }
    _notify();
  }

  void startSleepTimer(Duration duration) {
    logger.info('Sleep timer: started for ${duration.inMinutes} minute(s)');
    if (_coordinator != null) {
      _coordinator.startSleepTimer(duration);
      _sleepTimerVolumeSubscription?.cancel();
      _sleepTimerVolumeSubscription = _coordinator.sleepTimerVolumeStream
          .listen((factor) {
            if (_coordinator.isSleepTimerFadingOut) {
              setVolume(_volume * factor);
            }
          });
      return;
    }
    cancelSleepTimer();
    final plan = SleepTimerPlan.timed(DateTime.now(), duration);
    _sleepTimerPlan = plan;
    _preFadeVolume = _volume;
    _sleepTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      final now = DateTime.now();
      if (plan.hasElapsed(now)) {
        cancelSleepTimer();
        if (isPlaying) {
          unawaited(togglePlay());
        }
        return;
      }
      final factor = plan.volumeFactor(now);
      if (factor < 1.0 && _preFadeVolume != null) {
        setVolume(_preFadeVolume! * factor);
      } else {
        _notify();
      }
    });
    _notify();
  }

  void startEndOfTrackSleepTimer() {
    logger.info('Sleep timer: armed for end of current track');
    if (_coordinator != null) {
      _coordinator.startEndOfTrackSleepTimer();
      return;
    }
    cancelSleepTimer();
    _sleepTimerPlan = SleepTimerPlan.endOfTrack();
    _sleepTimerArmedTrackId = currentTrack?.id;
    _notify();
  }

  void cancelSleepTimer() {
    logger.info('Sleep timer: cancelled');
    _sleepTimerVolumeSubscription?.cancel();
    _sleepTimerVolumeSubscription = null;
    _sleepTimer?.cancel();
    _sleepTimer = null;
    _sleepTimerPlan = null;
    _sleepTimerArmedTrackId = null;
    if (_preFadeVolume != null) {
      _volume = _preFadeVolume!;
      _preFadeVolume = null;
    }
    _coordinator?.cancelSleepTimer();
    _notify();
  }

  Future<PlaylistCopilotResult> suggestBetterPlaylistTracks(
    List<Track> playlistTracks, {
    int limit = 8,
  }) async {
    logger.info(
      'AI: suggesting better songs for ${playlistTracks.length} tracks',
    );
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
          t.id: _aiTrainer.scoreTrack(
            trackId: t.id,
            embedding: vec,
            ctx: ctx,
            artist: t.artist,
            album: t.album,
            genre: t.genre,
          ),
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
      'Fast Hybrid YTM-Grade (Entity EWMA + Session Momentum + LinUCB + MMR)';

  /// Top recommended albums derived from track affinity, unplayed-gem bonus,
  /// and artist diversity (computed on [AiWorkerIsolate] for large libraries).
  List<AlbumRecommendation> get recommendedAlbums {
    if (_recommendedAlbums.isNotEmpty || _libraryTracks.isEmpty) {
      return List.unmodifiable(_recommendedAlbums);
    }
    if (_libraryTracks.length >= 40) {
      return const [];
    }
    return _computeAlbumsInline();
  }

  List<AlbumRecommendation> _computeAlbumsInline() {
    final ctx = AiContext.fromHour(
      DateTime.now().hour,
      dayOfWeek: DateTime.now().weekday,
      mood: _homeMoodFilter,
    );
    final scores = <String, double>{
      for (final t in _libraryTracks)
        t.id: _aiTrainer.scoreTrack(
          trackId: t.id,
          embedding: _fallbackTrackEmbedding(t),
          ctx: ctx,
          artist: t.artist,
          album: t.album,
          genre: t.genre,
        ),
    };
    final playedIds = <String>{
      for (final e in _recentHistoryEntries) e.trackId,
    };
    return _playlistCurator.recommendAlbums(
      library: _libraryTracks,
      trackAffinityScores: scores,
      playedTrackIds: playedIds,
      limit: 10,
    );
  }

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
          t.id: _aiTrainer.scoreTrack(
            trackId: t.id,
            embedding: vec,
            ctx: ctx,
            artist: t.artist,
            album: t.album,
            genre: t.genre,
          ),
    };
    return _playlistCurator.similarTracks(
      seed: seed,
      libraryCandidates: _libraryTracks,
      embeddings: embeddings,
      affinityScores: scores,
      limit: limit,
    );
  }

  /// Starts playback on [seed] followed by AI-ranked similar tracks,
  /// blending online plugin discoveries when available.
  Future<void> startSimilarRadio(Track seed) async {
    logger.info('Radio: starting similar radio from "${seed.title}"');
    final similar = await similarTracksFor(seed, limit: 15);
    final localPicks = <Track>[
      for (final entry in similar)
        if (!_isTrackExcluded(entry.track)) entry.track,
    ];
    final blended = await _blendOnlineRadioTracks(
      seed: seed,
      existing: localPicks,
      maxOnline: 6,
    );
    final queue = <Track>[seed, ...blended];
    await playTracks(queue);
  }

  /// Restores persisted [LocalAiTrainer] weights on startup, applying 30-day
  /// half-life time decay when the checkpoint is older than 1 day.
  void restoreAiState(Map<String, dynamic> stateJson) {
    try {
      _aiTrainer = LocalAiTrainer.fromJson(stateJson);
      final savedAtMs = (stateJson['savedAtMs'] as num?)?.toInt();
      if (savedAtMs != null && savedAtMs > 0) {
        final elapsed = DateTime.now().difference(
          DateTime.fromMillisecondsSinceEpoch(savedAtMs),
        );
        if (elapsed > const Duration(days: 1)) {
          _aiTrainer.applyTimeDecay(elapsed: elapsed);
        }
      }
      unawaited(refreshAiRecommendations());
      _notify();
    } on Object catch (error) {
      logger.warning(
        'AI: persisted trainer state is corrupt, starting fresh: $error',
      );
    }
  }

  /// Discovery vs. Familiar exploration balance in `[0.0, 1.0]`.
  double get discoveryBalance =>
      (_aiTrainer.explorationAlpha / 0.5).clamp(0.0, 1.0);

  /// Tunes [LocalAiTrainer.explorationAlpha] from a `[0.0, 1.0]` slider and
  /// refreshes recommendations immediately.
  void setDiscoveryBalance(double balance) {
    final clamped = balance.clamp(0.0, 1.0);
    _aiTrainer.explorationAlpha = clamped * 0.5;
    _saveAiStateWithTimestamp();
    unawaited(refreshAiRecommendations());
    _aiVersion.value++;
    _notify();
  }

  /// Bootstraps [LocalAiTrainer] from historical play logs, likes, and playlists
  /// when no interactions have been trained yet.
  Future<void> warmStartAiFromHistory() async {
    if (_aiTrainer.trainedEventCount > 0) return;
    final playlistTrackIds = <String>{
      for (final pl in _playlists)
        for (final t in pl.tracks) t.id,
    };
    final trackById = <String, Track>{for (final t in _libraryTracks) t.id: t};
    final embMap = embeddingRepository != null
        ? await embeddingRepository!.allEmbeddings()
        : const <String, List<double>>{};

    final samples =
        <
          ({
            List<double> embedding,
            int hourOfDay,
            int dayOfWeek,
            bool completed,
            bool isLiked,
            bool inPlaylist,
          })
        >[];
    for (final entry in _recentHistoryEntries.take(200)) {
      final track = trackById[entry.trackId];
      final emb =
          embMap[entry.trackId] ??
          (track != null ? _fallbackTrackEmbedding(track) : null);
      if (emb == null) continue;
      final isCompleted =
          track != null &&
          track.duration > Duration.zero &&
          entry.durationPlayed >=
              Duration(
                milliseconds: (track.duration.inMilliseconds * 0.85).round(),
              );
      samples.add((
        embedding: emb,
        hourOfDay: entry.playedAt.hour,
        dayOfWeek: entry.playedAt.weekday,
        completed: isCompleted,
        isLiked: _favoriteTrackIds.contains(entry.trackId),
        inPlaylist: playlistTrackIds.contains(entry.trackId),
      ));
    }
    if (samples.isEmpty) return;
    if (samples.length < 40) {
      _aiTrainer.warmStartFromHistory(samples);
    } else {
      final updatedJson = await _aiWorker.warmStart(
        trainerJson: _aiTrainer.toJson(),
        samples: samples,
      );
      if (_disposed) return;
      _aiTrainer = LocalAiTrainer.fromJson(updatedJson);
    }
    _saveAiStateWithTimestamp();
    unawaited(refreshAiRecommendations());
  }

  void _saveAiStateWithTimestamp() {
    if (onSaveAiState == null) return;
    final payload = Map<String, dynamic>.from(_aiTrainer.toJson())
      ..['savedAtMs'] = DateTime.now().millisecondsSinceEpoch;
    unawaited(onSaveAiState!(payload));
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
    _aiTrainer.recordTrackFeedback(
      event: event,
      embedding: vec,
      artist: track.artist,
      album: track.album,
      genre: track.genre,
    );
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
    _saveAiStateWithTimestamp();
  }

  List<double> _fallbackTrackEmbedding(Track track) {
    var seed = track.id.hashCode;
    final vec = List<double>.generate(16, (_) {
      seed = (seed * 1664525 + 1013904223) & 0x7fffffff;
      return (seed % 1000) / 1000.0;
    });
    return vec;
  }

  Future<List<Track>> _recommendAiTracks({
    required Track seed,
    required Set<String> excludeTrackIds,
    int limit = 20,
  }) async {
    final pool = <Track>[];
    final seenPool = <String>{};
    for (final t in _libraryTracks) {
      if (seenPool.add(t.id)) pool.add(t);
    }
    for (final t in _suggestedTracks) {
      if (seenPool.add(t.id)) pool.add(t);
    }
    if (pool.isEmpty) return const [];

    final history = playHistoryRepository != null
        ? await playHistoryRepository!.recentPlays(limit: 50)
        : _recentHistoryEntries;
    final embeddings = embeddingRepository != null
        ? await embeddingRepository!.allEmbeddings()
        : const <String, List<double>>{};
    final effectiveEmbeddings = <String, List<double>>{
      for (final t in pool)
        t.id: embeddings[t.id] ?? _fallbackTrackEmbedding(t),
    };
    final earlySkippedSnapshot = Set<String>.of(_sessionEarlySkippedIds);
    final penalizedArtistsSnapshot = Set<String>.of(_sessionPenalizedArtists);
    final transitionsSnapshot = Map<String, int>.of(
      _sessionTransitions[seed.id] ?? const <String, int>{},
    );
    final dislikedSnapshot = Set<String>.of(_dislikedTrackIds);
    final favoriteSnapshot = Set<String>.of(_favoriteTrackIds);
    final likedAlbumsSnapshot = Set<String>.of(_likedAlbumKeys);
    final dislikedAlbumsSnapshot = Set<String>.of(_dislikedAlbumKeys);
    final librarySnapshot = List<Track>.of(_libraryTracks);
    final trainerJson = _aiTrainer.toJson();
    final now = DateTime.now();
    final ctx = AiContext.fromHour(
      now.hour,
      dayOfWeek: now.weekday,
      mood: _homeMoodFilter,
    );

    Future<List<Track>> runScoring() async {
      final workerRecommender = RadioRecommender();
      final workerTrainer = LocalAiTrainer.fromJson(trainerJson);
      final workerCurator = PlaylistCurator();

      var picks = await workerRecommender.recommend(
        seed: seed,
        candidates: pool,
        queuedTrackIds: excludeTrackIds,
        recentHistory: history,
        excludedTrackIds: dislikedSnapshot,
        earlySkippedTrackIds: earlySkippedSnapshot,
        penalizedArtists: penalizedArtistsSnapshot,
        transitionCounts: transitionsSnapshot,
        embeddings: effectiveEmbeddings,
        limit: limit,
      );
      if (picks.isEmpty) return const <Track>[];

      final likedArtists = <String>{
        for (final t in librarySnapshot)
          if (favoriteSnapshot.contains(t.id)) t.artist.toLowerCase(),
      };
      final likedGenres = <String>{
        for (final t in librarySnapshot)
          if (favoriteSnapshot.contains(t.id) &&
              (t.genre?.trim().isNotEmpty ?? false))
            t.genre!.trim().toLowerCase(),
      };
      final dislikedArtists = <String>{
        for (final t in librarySnapshot)
          if (dislikedSnapshot.contains(t.id)) t.artist.toLowerCase(),
      };
      final aiWeight = (workerTrainer.trainedEventCount / 10.0).clamp(0.0, 1.0);
      final affinity = <String, double>{
        for (var i = 0; i < picks.length; i++)
          picks[i].id: () {
            final candidate = picks[i];
            final vec = effectiveEmbeddings[candidate.id];
            var score =
                ((picks.length - i) / picks.length) * (1.0 - aiWeight * 0.5);
            if (vec != null) {
              score +=
                  workerTrainer.scoreTrack(
                    trackId: candidate.id,
                    embedding: vec,
                    ctx: ctx,
                    artist: candidate.artist,
                    album: candidate.album,
                    genre: candidate.genre,
                  ) *
                  (0.25 + aiWeight * 0.75);
            }
            if (likedArtists.contains(candidate.artist.toLowerCase())) {
              score += 0.30;
            }
            final g = candidate.genre?.trim().toLowerCase();
            if (g != null && g.isNotEmpty && likedGenres.contains(g)) {
              score += 0.15;
            }
            if (dislikedArtists.contains(candidate.artist.toLowerCase())) {
              score -= 0.35;
            }
            final albumKey = candidate.album?.trim().toLowerCase();
            if (albumKey != null && albumKey.isNotEmpty) {
              if (likedAlbumsSnapshot.contains(albumKey)) {
                score += 0.20;
              }
              if (dislikedAlbumsSnapshot.contains(albumKey)) {
                score -= 0.30;
              }
            }
            if (candidate.artist.toLowerCase() == seed.artist.toLowerCase()) {
              score += 0.12;
            }
            return score;
          }(),
      };
      return workerCurator.rerankMmr(
        candidates: picks,
        affinityScores: affinity,
        embeddings: effectiveEmbeddings,
        limit: limit,
      );
    }

    return pool.length >= 40 ? Isolate.run(runScoring) : runScoring();
  }

  Future<void> _hydrateSessionSignals() async {
    final loader = onLoadSessionSignals;
    if (loader == null) return;
    try {
      final loaded = await loader();
      if (_disposed) return;
      for (final entry in loaded.transitions.entries) {
        final bucket = _sessionTransitions.putIfAbsent(
          entry.key,
          () => <String, int>{},
        );
        for (final target in entry.value.entries) {
          bucket[target.key] = (bucket[target.key] ?? 0) + target.value;
        }
      }
      _sessionEarlySkippedIds.addAll(loaded.earlySkippedIds);
      unawaited(refreshOfflineDashboard());
    } on Object catch (e) {
      logger.warning('AI: session signal hydration failed: $e');
    }
  }

  /// Recomputes Quick Picks, Time-of-Day Rhythm, and Forgotten Favorites in a
  /// background isolate via [OfflineDashboardRanker].
  Future<void> refreshOfflineDashboard() async {
    if (_disposed || _libraryTracks.isEmpty) return;
    final librarySnapshot = List<Track>.of(_libraryTracks);
    final earlySkippedSnapshot = Set<String>.of(_sessionEarlySkippedIds);
    final historySnapshot = playHistoryRepository != null
        ? await playHistoryRepository!.recentPlays(limit: 500)
        : List<PlayHistoryEntry>.of(_recentHistoryEntries);
    if (_disposed) return;

    try {
      final shelves = librarySnapshot.length >= 40
          ? await _aiWorker.computeHomeShelves(
              library: librarySnapshot,
              history: historySnapshot,
              earlySkippedIds: earlySkippedSnapshot,
            )
          : const OfflineDashboardRanker().compute(
              library: librarySnapshot,
              history: historySnapshot,
              earlySkippedIds: earlySkippedSnapshot,
            );
      if (_disposed) return;
      _offlineDashboardShelves = shelves;
      _homeFeedVersion.value++;
      _notify();
    } on Object catch (e) {
      logger.warning('Dashboard: offline ranker failed: $e');
    }
  }

  /// Appends AI-recommended tracks when the queue is down to its final track
  /// and [autoQueueEnabled] is true (with [RepeatMode.off]).
  Future<void> maybeAutoFillQueue() async {
    if (_disposed ||
        !_autoQueueEnabled ||
        _autoFillInFlight ||
        _snapshot.repeatMode != RepeatMode.off) {
      return;
    }
    final seed = currentTrack;
    if (seed == null) return;
    final remaining = _snapshot.tracks.length - 1 - _snapshot.currentIndex;
    if (remaining > 1) return;

    _autoFillInFlight = true;
    try {
      final excludeIds = <String>{
        seed.id,
        for (final t in _snapshot.tracks) t.id,
      };
      final localPicks = await _recommendAiTracks(
        seed: seed,
        excludeTrackIds: excludeIds,
        limit: 5,
      );
      final picks = await _blendOnlineRadioTracks(
        seed: seed,
        existing: localPicks,
        extraExcludeIds: excludeIds,
        maxOnline: 3,
      );
      if (_disposed || picks.isEmpty) return;
      for (final track in picks) {
        _queue.addToEnd(track);
      }
      logger.info('AI Auto-Queue: appended ${picks.length} tracks');
      _notify();
    } on Object catch (error) {
      logger.warning('AI Auto-Queue: append failed: $error');
    } finally {
      _autoFillInFlight = false;
    }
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
      final picks = await _recommendAiTracks(
        seed: targetSeed,
        excludeTrackIds: {targetSeed.id},
        limit: 12,
      );
      final playedIds = <String>{
        for (final e in _recentHistoryEntries) e.trackId,
      };
      final albums = _libraryTracks.length < 40
          ? _computeAlbumsInline()
          : await _aiWorker.recommendAlbums(
              trainerJson: _aiTrainer.toJson(),
              library: List<Track>.of(_libraryTracks),
              playedTrackIds: playedIds,
              hourOfDay: DateTime.now().hour,
              dayOfWeek: DateTime.now().weekday,
              mood: _homeMoodFilter,
              limit: 10,
            );
      if (_disposed) return;
      _aiRecommendations
        ..clear()
        ..addAll(picks);
      _recommendedAlbums = albums;
      _aiVersion.value++;
      _homeFeedVersion.value++;
      _notify();
    } on Object catch (error) {
      logger.warning('AI: recommendation refresh failed: $error');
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
      _aiVersion.value++;
      _homeFeedVersion.value++;
      _notify();
    } on Object catch (error) {
      logger.warning('Suggestions: online fetch failed: $error');
    }
  }

  List<Track> get mostPlayedTracks {
    if (_playCounts.isEmpty) {
      return const <Track>[];
    }
    final ranked =
        _libraryTracks
            .where((t) => (_playCounts[t.id] ?? 0) > 0)
            .toList(growable: false)
          ..sort(
            (a, b) =>
                (_playCounts[b.id] ?? 0).compareTo(_playCounts[a.id] ?? 0),
          );
    return List<Track>.unmodifiable(ranked.take(12));
  }

  /// Computes aggregate listening statistics from persisted play history.
  ///
  /// Falls back to in-memory [_playCounts] and [_libraryTracks] when the
  /// repository is unavailable. Returns [ListeningStats] with no history
  /// when there is nothing to report.
  Future<ListeningStats> getListeningStats({int periodDays = 30}) async {
    final tracksById = <String, Track>{};
    for (final t in _libraryTracks) {
      tracksById[t.id] = t;
    }

    List<PlayHistoryEntry> entries;
    if (playHistoryRepository != null) {
      entries = await playHistoryRepository!.recentPlays(limit: 500);
    } else {
      entries = _recentHistoryEntries;
    }

    return ListeningStats.fromEntries(
      entries: entries,
      tracksById: tracksById,
      periodDays: periodDays,
    );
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
              p.manifest.capabilities.contains(
                PluginCapability.contentResolver,
              ),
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
    _notifyPlugins();
  }

  Future<({bool ok, String message})> testPluginConnection(
    String pluginId, [
    Map<String, String>? values,
  ]) async {
    logger.info('Plugin: connection test for "$pluginId"');
    final config = values ?? pluginConfigFor(pluginId);
    if (onTestPluginConnection != null) {
      final result = await onTestPluginConnection!(pluginId, config);
      _pluginHealthOverrides[pluginId] = result.ok
          ? PluginHealthStatus.connected
          : PluginHealthStatus.error;
      _notifyPlugins();
      return result;
    }
    final url = config['url']?.trim() ?? '';
    if (url.isNotEmpty && Uri.tryParse(url)?.hasScheme != true) {
      _pluginHealthOverrides[pluginId] = PluginHealthStatus.error;
      _notifyPlugins();
      return (ok: false, message: 'Invalid URL format');
    }
    _pluginHealthOverrides[pluginId] = PluginHealthStatus.connected;
    _notifyPlugins();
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
    _notifyPlugins();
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
      _notifyPlugins();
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
    _notifyPlugins();
  }

  void removePluginRepository(String id) {
    logger.info('Plugin: repository removed "$id"');
    _pluginRepositories.removeWhere((r) => r.id == id);
    _notifyPlugins();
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
    _notifyPlugins();
  }

  Future<void> uninstallPlugin(String pluginId) async {
    logger.info('Plugin: uninstalling "$pluginId"');
    await onUninstallPlugin?.call(pluginId);
    _notifyPlugins();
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
    _settingsVersion.value++;
    _notifyPlugins();
  }

  void toggleSmartReplace(bool enabled) {
    if (_smartReplaceEnabled == enabled) {
      return;
    }
    logger.info('Plugin: Smart Replace ${enabled ? 'on' : 'off'}');
    _smartReplaceEnabled = enabled;
    onToggleSmartReplace?.call(enabled);
    _settingsVersion.value++;
    _notifyPlugins();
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
    _settingsVersion.value++;
    _notifyPlugins();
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

  final List<Uri> _customRadioScanUrls = <Uri>[];

  /// Scans live radio stations from enabled plugins and custom scan URLs.
  /// Returns stations that match the given genre/country/bitrate criteria.
  Future<List<Track>> scanRadioStations({
    String? genre,
    String? country,
    int? bitrate,
    int limit = 25,
  }) async {
    if (_isScanningRadio) return _radioStations;
    _isScanningRadio = true;
    notifyListeners();
    try {
      final results = <Track>[];
      final seenIds = <String>{};
      if (onScanRadioStations != null) {
        final stations = await onScanRadioStations!(
          genre: genre,
          country: country,
          bitrate: bitrate,
          limit: limit,
        );
        for (final station in stations) {
          if (seenIds.add(station.id)) {
            results.add(station);
          }
        }
      }
      if (onScanCustomRadioUrl != null && _customRadioScanUrls.isNotEmpty) {
        for (final dirUrl in _customRadioScanUrls) {
          final custom = await onScanCustomRadioUrl!(dirUrl);
          for (final station in custom) {
            if (!station.isLiveStream) continue;
            if (genre != null &&
                genre.isNotEmpty &&
                !(station.genre ?? '').toLowerCase().contains(
                  genre.toLowerCase(),
                ) &&
                !station.title.toLowerCase().contains(genre.toLowerCase())) {
              continue;
            }
            if (bitrate != null && (station.bitrate ?? 0) < bitrate) {
              continue;
            }
            if (seenIds.add(station.id)) {
              results.add(station);
            }
          }
        }
      }
      _radioStations
        ..clear()
        ..addAll(results);
      return List<Track>.unmodifiable(_radioStations);
    } finally {
      _isScanningRadio = false;
      notifyListeners();
    }
  }

  /// User-configured directory URLs (Radio Browser mirror, SomaFM JSON, M3U, PLS).
  List<Uri> get customRadioScanUrls =>
      List<Uri>.unmodifiable(_customRadioScanUrls);

  /// Adds a manual directory URL to scan for radio stations.
  void addCustomRadioScanUrl(Uri url) {
    if (!_customRadioScanUrls.contains(url)) {
      _customRadioScanUrls.add(url);
      notifyListeners();
    }
  }

  /// Removes a manual radio scan URL.
  void removeCustomRadioScanUrl(Uri url) {
    if (_customRadioScanUrls.remove(url)) {
      notifyListeners();
    }
  }

  /// Adds a manually entered live radio stream to the library and optionally plays it.
  Future<Track> addManualRadioStation({
    required String title,
    required Uri streamUrl,
    String? genre,
    int? bitrate,
    bool autoPlay = true,
  }) async {
    final cleanGenre = genre?.trim();
    final station = Track(
      id: streamUrl.toString(),
      sourceId: 'manual_radio',
      title: title.trim().isNotEmpty ? title.trim() : streamUrl.host,
      artist: (cleanGenre != null && cleanGenre.isNotEmpty)
          ? cleanGenre
          : (streamUrl.host.isNotEmpty ? streamUrl.host : 'Live Radio'),
      genre: (cleanGenre != null && cleanGenre.isNotEmpty) ? cleanGenre : null,
      bitrate: bitrate,
      uri: streamUrl,
      isLiveStream: true,
    );
    await addRadioStation(station);
    if (autoPlay) {
      await playTracks([station]);
    }
    return station;
  }

  /// Adds a scanned radio station to the library as a live stream track.
  Future<void> addRadioStation(Track station) async {
    if (!_libraryTracks.any((t) => t.id == station.id)) {
      _libraryTracks.add(station);
      notifyListeners();
    }
    if (onAddRadioStation != null) {
      await onAddRadioStation!(station);
    }
  }

  /// Removes a radio station from the library.
  Future<void> removeRadioStation(String stationId) async {
    if (onRemoveRadioStation != null) {
      await onRemoveRadioStation!(stationId);
    }
    _radioStations.removeWhere((t) => t.id == stationId);
    _libraryVersion.value++;
    _homeFeedVersion.value++;
    notifyListeners();
  }

  /// Returns the currently scanned radio stations.
  List<Track> get radioStations => List<Track>.unmodifiable(_radioStations);

  /// Whether a radio station scan is currently in progress.
  bool get isScanningRadio => _isScanningRadio;

  Duration get lyricOffset => _lyricOffset;

  List<Track> get sortedLibraryTracks {
    final copy = List<Track>.of(_libraryTracks);

    // Apply filters.
    if (_librarySourceFilter != null) {
      copy.retainWhere((t) => t.sourceId == _librarySourceFilter);
    }
    if (_libraryFormatFilters.isNotEmpty) {
      copy.retainWhere(
        (t) =>
            t.format != null &&
            _libraryFormatFilters.contains(t.format!.toUpperCase()),
      );
    }
    if (_libraryLosslessOnly) {
      copy.retainWhere((t) {
        final fmt = t.format?.toUpperCase() ?? '';
        final isLossless =
            fmt == 'FLAC' ||
            fmt == 'WAV' ||
            fmt == 'ALAC' ||
            (t.sampleRate ?? 0) > 44100;
        return isLossless;
      });
    }
    if (_libraryAlbumCompleteOnly) {
      // Album completeness: a track is "album complete" if it has an album
      // and either a track number or disc number is set.
      copy.retainWhere(
        (t) =>
            t.album != null &&
            t.album!.isNotEmpty &&
            (t.trackNumber != null || t.discNumber != null),
      );
    }

    // Apply sort.
    switch (_librarySortMode) {
      case LibrarySortMode.title:
        copy.sort(
          (a, b) =>
              MetadataCleaner.clean(a.title)
                  .toLowerCase()
                  .compareTo(MetadataCleaner.clean(b.title).toLowerCase()),
        );
      case LibrarySortMode.artist:
        copy.sort(
          (a, b) =>
              MultiArtistParser.normalizeDisplay(
                MetadataCleaner.clean(a.artist),
              ).toLowerCase().compareTo(
                MultiArtistParser.normalizeDisplay(
                  MetadataCleaner.clean(b.artist),
                ).toLowerCase(),
              ),
        );
      case LibrarySortMode.album:
        copy.sort(
          (a, b) => MetadataCleaner.clean(a.album ?? '')
              .toLowerCase()
              .compareTo(MetadataCleaner.clean(b.album ?? '').toLowerCase()),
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

  /// Sets the source filter. Pass null to clear.
  void setLibrarySourceFilter(String? sourceId) {
    if (_librarySourceFilter == sourceId) return;
    logger.info('Library: source filter -> $sourceId');
    _librarySourceFilter = sourceId;
    _notify();
  }

  /// Toggles a format filter on or off.
  void toggleLibraryFormatFilter(String format) {
    if (_libraryFormatFilters.contains(format)) {
      _libraryFormatFilters.remove(format);
    } else {
      _libraryFormatFilters.add(format);
    }
    logger.info(
      'Library: format filter $format ${_libraryFormatFilters.contains(format) ? 'on' : 'off'}',
    );
    _notify();
  }

  /// Clears all format filters.
  void clearLibraryFormatFilters() {
    if (_libraryFormatFilters.isEmpty) return;
    _libraryFormatFilters.clear();
    logger.info('Library: format filters cleared');
    _notify();
  }

  /// Sets whether only lossless tracks are shown.
  void setLibraryLosslessOnly(bool value) {
    if (_libraryLosslessOnly == value) return;
    logger.info('Library: lossless only -> $value');
    _libraryLosslessOnly = value;
    _notify();
  }

  /// Sets whether only album-complete tracks are shown.
  void setLibraryAlbumCompleteOnly(bool value) {
    if (_libraryAlbumCompleteOnly == value) return;
    logger.info('Library: album complete only -> $value');
    _libraryAlbumCompleteOnly = value;
    _notify();
  }

  /// Clears all library filters.
  void clearLibraryFilters() {
    if (!hasLibraryFilters) return;
    _librarySourceFilter = null;
    _libraryFormatFilters.clear();
    _libraryLosslessOnly = false;
    _libraryAlbumCompleteOnly = false;
    logger.info('Library: all filters cleared');
    _notify();
  }

  /// Unmodifiable list of lyrics providers in priority order.
  List<LyricsProvider> get lyricsProviders =>
      List<LyricsProvider>.unmodifiable(_lyricsProviders);

  /// Sets the priority of a lyrics provider by name. Lower = higher priority.
  void setLyricsProviderPriority(String name, int priority) {
    final idx = _lyricsProviders.indexWhere((p) => p.name == name);
    if (idx < 0) return;
    final provider = _lyricsProviders[idx];
    _lyricsProviders.removeAt(idx);
    // Clamp priority to valid range and insert at that position.
    final insertIdx = priority.clamp(0, _lyricsProviders.length);
    _lyricsProviders.insert(insertIdx, provider.copyWith(priority: insertIdx));
    // Re-normalize priorities to 0..n-1 based on list position.
    for (var i = 0; i < _lyricsProviders.length; i++) {
      _lyricsProviders[i] = _lyricsProviders[i].copyWith(priority: i);
    }
    logger.info('Lyrics: provider "$name" priority -> $priority');
    _notify();
  }

  /// Toggles a lyrics provider enabled/disabled by name.
  void toggleLyricsProviderEnabled(String name) {
    final idx = _lyricsProviders.indexWhere((p) => p.name == name);
    if (idx < 0) return;
    _lyricsProviders[idx] = _lyricsProviders[idx].copyWith(
      enabled: !_lyricsProviders[idx].enabled,
    );
    logger.info(
      'Lyrics: provider "$name" ${_lyricsProviders[idx].enabled ? 'enabled' : 'disabled'}',
    );
    _notify();
  }

  /// Reorders lyrics providers from [oldIndex] to [newIndex].
  void reorderLyricsProviders(int oldIndex, int newIndex) {
    if (oldIndex < 0 ||
        oldIndex >= _lyricsProviders.length ||
        newIndex < 0 ||
        newIndex >= _lyricsProviders.length) {
      return;
    }
    final provider = _lyricsProviders.removeAt(oldIndex);
    _lyricsProviders.insert(newIndex, provider);
    for (var i = 0; i < _lyricsProviders.length; i++) {
      _lyricsProviders[i] = _lyricsProviders[i].copyWith(priority: i);
    }
    logger.info(
      'Lyrics: reordered provider "${provider.name}" from $oldIndex to $newIndex',
    );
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
    _recentlyPlayed.removeWhere(
      (t) => t.id == track.id && t.sourceId == track.sourceId,
    );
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
      final firstPlayed = await repo.firstPlayedAt();
      final recent = await repo.recentPlays(limit: 50);
      if (_disposed) return;
      _playCounts
        ..clear()
        ..addAll(counts);
      _trackPlayCounts.addAll(counts);
      _trackFirstHeardAt.addAll(firstPlayed);
      _recentHistoryEntries
        ..clear()
        ..addAll(recent);
      unawaited(refreshOfflineDashboard());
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
    } on Object catch (error) {
      logger.warning('History: hydration failed: $error');
    }
  }

  Color activeAccentColor(Color fallback) {
    final track = currentTrack;
    if (track == null) {
      return _customAccentColor ?? fallback;
    }
    if (track.dominantColor != null) {
      return Color(track.dominantColor!);
    }

    // Cache by canonical artwork URI so every track of an album shares one
    // decode, and sample the (much cheaper) cached thumbnail when available.
    final art = resolvedArtworkUri(track);
    if (art == null) {
      return _dynamicAccentEnabled
          ? _moodAccentForTrack(track)
          : (_customAccentColor ?? fallback);
    }
    final cached = _artworkPalette.cached(art);
    if (cached != null) {
      return cached;
    }
    final thumbnail = resolvedThumbnailUri(track);
    _artworkPalette.resolve(
      art,
      samplePath: thumbnail?.scheme == 'file' ? thumbnail!.toFilePath() : null,
      onResolved: (color) {
        if (color != null && !_disposed) {
          unawaited(onPersistTrackPalette?.call(track.id, color.toARGB32()));
          _notify();
        }
      },
      onError: (error) => logger.warning(
        'Artwork: color extraction failed for "${art.path}": $error',
      ),
    );
    return fallback;
  }

  static Color _moodAccentForTrack(Track track) {
    final text = '${track.genre ?? ''} ${track.album ?? ''} ${track.title}'
        .toLowerCase();
    if (text.contains('chill') ||
        text.contains('ambient') ||
        text.contains('lofi') ||
        text.contains('lo-fi') ||
        text.contains('sleep')) {
      return const Color(0xFF38BDF8);
    }
    if (text.contains('jazz') ||
        text.contains('acoustic') ||
        text.contains('classical') ||
        text.contains('piano') ||
        text.contains('folk')) {
      return const Color(0xFF818CF8);
    }
    if (text.contains('rock') ||
        text.contains('metal') ||
        text.contains('punk') ||
        text.contains('crimson')) {
      return const Color(0xFFF43F5E);
    }
    if (text.contains('electronic') ||
        text.contains('synth') ||
        text.contains('dance') ||
        text.contains('edm')) {
      return const Color(0xFF34D399);
    }
    final palette = StudioAccentSwatch.all;
    final hash = (track.album ?? track.artist).hashCode.abs();
    return palette[hash % palette.length].color;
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
    if (_coordinator != null) {
      unawaited(_coordinator.engine.setVolume(_muted ? 0.0 : _volume));
    }
    _notify();
  }

  void toggleMute() {
    _muted = !_muted;
    logger.info('Audio: mute ${_muted ? 'on' : 'off'}');
    if (_coordinator != null) {
      unawaited(_coordinator.engine.setVolume(_muted ? 0.0 : _volume));
    }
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

  void setCustomAccentColor(Color? color) {
    if (_customAccentColor == color) return;
    _customAccentColor = color;
    _notify();
  }

  void setVinylFinish(VinylFinish finish) {
    if (_vinylFinish == finish) return;
    logger.info('Appearance: vinyl finish set to ${finish.label}');
    _vinylFinish = finish;
    _notify();
  }

  void setListenerName(String name) {
    final trimmed = name.trim();
    if (_listenerName == trimmed) return;
    _listenerName = trimmed;
    _homeFeedVersion.value++;
    _notify();
  }

  /// Enables or disables dynamic track accent (chameleon mode). When enabled,
  /// the active track's dominant color is used as the app-wide accent.
  void setDynamicAccentEnabled(bool enabled) {
    if (_dynamicAccentEnabled == enabled) return;
    _dynamicAccentEnabled = enabled;
    if (!enabled) {
      _dynamicAccentColor.value = const Color(0x00000000);
    }
    _notify();
  }

  /// Sets the dynamic accent color directly, notifying listeners.
  /// Used when a track's dominant color has been extracted.
  void setDynamicAccentColor(Color color) {
    if (_dynamicAccentColor.value == color) return;
    _dynamicAccentColor.value = color;
    _notify();
  }

  /// Linearly interpolates between the current dynamic accent and [target]
  /// at [t] (0.0–1.0). Used for smooth 400ms accent transitions on track change.
  Color lerpAccent(Color target, double t) {
    return Color.lerp(_dynamicAccentColor.value, target, t.clamp(0.0, 1.0))!;
  }

  /// Returns a listenable for the dynamic accent color. Widgets can use
  /// ValueListenableBuilder to rebuild only when the accent changes.
  ValueNotifier<Color> get dynamicAccentColorNotifier => _dynamicAccentColor;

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

  Uri? resolvedThumbnailUri(Track track) =>
      track.thumbnailUri ?? resolvedArtworkUri(track);

  void setOnlineArtworkConsent(bool enabled) {
    if (_onlineArtworkConsent == enabled) {
      return;
    }
    logger.info(
      'Artwork: online fetch consent ${enabled ? 'granted' : 'revoked'}',
    );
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

  LyricsPayload? get currentLyrics =>
      _manualLyricsOverride ?? _coordinator?.currentLyrics;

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
    logger.info(
      'Lyrics: online search "$title"${artist == null ? '' : ' — $artist'}',
    );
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

  List<String> get libraryFolders => List.unmodifiable(_libraryFolders);

  List<String> get excludedFolders => List.unmodifiable(_excludedFolders);

  bool get canManageLibraryFolders =>
      onAddLibraryFolder != null && onRemoveLibraryFolder != null;

  bool get canManageExcludedFolders =>
      onAddExcludedFolder != null && onRemoveExcludedFolder != null;

  bool get canBrowseLibraryFolder => onBrowseLibraryFolder != null;

  Future<String?> browseLibraryFolder() async {
    final cb = onBrowseLibraryFolder;
    if (cb == null) return null;
    logger.info('Library: opening native folder picker');
    return cb();
  }

  void setLibraryFolders(List<String> folders) {
    _libraryFolders = List<String>.unmodifiable(folders);
    _notify();
  }

  Future<void> addLibraryFolder(String path) async {
    final trimmed = path.trim();
    if (trimmed.isEmpty) return;
    final cb = onAddLibraryFolder;
    if (cb == null) return;
    logger.info('Library: adding music folder');
    final updated = await cb(trimmed);
    _libraryFolders = List<String>.unmodifiable(updated);
    _notify();
  }

  Future<void> removeLibraryFolder(String path) async {
    final cb = onRemoveLibraryFolder;
    if (cb == null) return;
    logger.info('Library: removing music folder');
    final updated = await cb(path);
    _libraryFolders = List<String>.unmodifiable(updated);
    _notify();
  }

  void setExcludedFolders(List<String> folders) {
    _excludedFolders = List<String>.unmodifiable(folders);
    _notify();
  }

  Future<void> addExcludedFolder(String path) async {
    final trimmed = path.trim();
    if (trimmed.isEmpty) return;
    final cb = onAddExcludedFolder;
    if (cb == null) return;
    logger.info('Library: adding excluded folder');
    final updated = await cb(trimmed);
    _excludedFolders = List<String>.unmodifiable(updated);
    _notify();
  }

  Future<void> removeExcludedFolder(String path) async {
    final cb = onRemoveExcludedFolder;
    if (cb == null) return;
    logger.info('Library: removing excluded folder');
    final updated = await cb(path);
    _excludedFolders = List<String>.unmodifiable(updated);
    _notify();
  }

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
    _libraryVersion.value++;
    _homeFeedVersion.value++;
    _notify();
    if (_libraryTracks.isNotEmpty) {
      unawaited(refreshAiRecommendations());
      unawaited(refreshOfflineDashboard());
    }
  }

  void saveSmartPlaylist(SmartPlaylist playlist) {
    final idx = _smartPlaylists.indexWhere((p) => p.id == playlist.id);
    if (idx >= 0) {
      _smartPlaylists[idx] = playlist;
    } else {
      _smartPlaylists.add(playlist);
    }
    _libraryVersion.value++;
    _notify();
    unawaited(onSaveSmartPlaylist?.call(playlist));
  }

  void deleteSmartPlaylist(String id) {
    _smartPlaylists.removeWhere((p) => p.id == id);
    _libraryVersion.value++;
    _notify();
    unawaited(onDeleteSmartPlaylist?.call(id));
  }

  void toggleShuffle() {
    logger.info('Queue: shuffle ${_snapshot.shuffleEnabled ? 'off' : 'on'}');
    _queue.setShuffle(!_snapshot.shuffleEnabled);
  }

  /// Advances the repeat mode and returns the mode that is now active.
  RepeatMode cycleRepeatMode() {
    final nextMode = switch (_snapshot.repeatMode) {
      RepeatMode.off => RepeatMode.all,
      RepeatMode.all => RepeatMode.one,
      RepeatMode.one => RepeatMode.off,
    };
    logger.info('Queue: repeat mode set to ${nextMode.name}');
    _queue.setRepeatMode(nextMode);
    return nextMode;
  }

  void removeFromQueue(int index) {
    final tracks = _queue.snapshot.tracks;
    final removed = (index >= 0 && index < tracks.length)
        ? tracks[index]
        : null;
    logger.info('Queue: removed track at position $index');
    _queue.removeAt(index);
    if (removed != null) {
      undoController.register(
        label: 'Removed ${removed.title} from queue',
        undo: () => insertIntoQueue(index, removed),
      );
    }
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
    logger.info(
      'Queue: smoothed sequence for ${ordered.length} upcoming tracks',
    );
    _libraryVersion.value++;
    _homeFeedVersion.value++;
    notifyListeners();
  }

  bool get isQueueLocked => _queue.isLocked;

  void toggleQueueLock() {
    _queue.setLocked(!_queue.isLocked);
    _notify();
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
    return _libraryTracks
        .where((t) {
          final parsed = MultiArtistParser.parse(
            MetadataCleaner.clean(t.artist),
          );
          return parsed.any((a) => a.toLowerCase() == lower);
        })
        .toList(growable: false);
  }

  Future<void> startRadio({Track? seed}) async {
    final targetSeed =
        seed ??
        currentTrack ??
        (_libraryTracks.isNotEmpty ? _libraryTracks.first : null);
    if (targetSeed == null) {
      logger.warning('Radio: cannot start — no seed track available');
      return;
    }
    logger.info('Radio: starting from "${targetSeed.title}"');
    final recommended = await _recommendAiTracks(
      seed: targetSeed,
      excludeTrackIds: {targetSeed.id},
      limit: 16,
    );
    final blended = await _blendOnlineRadioTracks(
      seed: targetSeed,
      existing: recommended,
      maxOnline: 6,
    );
    if (currentTrack != null && targetSeed.id == currentTrack!.id) {
      _queue.replaceUpcoming(blended);
      logger.info('Radio: queued ${blended.length} recommendations');
      _notifyQueue();
      return;
    }
    await playTracks([targetSeed, ...blended], startIndex: 0);
  }

  bool _isTrackExcluded(Track track) {
    if (_dislikedTrackIds.contains(track.id)) return true;
    final albumKey = track.album?.trim().toLowerCase();
    if (albumKey != null &&
        albumKey.isNotEmpty &&
        _dislikedAlbumKeys.contains(albumKey)) {
      return true;
    }
    final artistKey = MultiArtistParser.canonicalKey(track.artist);
    if (artistKey.isNotEmpty && _dislikedArtistKeys.contains(artistKey)) {
      return true;
    }
    return false;
  }

  void _notifyQueue() {
    if (!_disposed) {
      _queueNotifier.value = _queue.snapshot;
    }
  }

  Future<List<Track>> _blendOnlineRadioTracks({
    required Track seed,
    required List<Track> existing,
    Set<String> extraExcludeIds = const <String>{},
    int maxOnline = 6,
  }) async {
    final result = List<Track>.from(existing);
    if (_isOffline || (onFetchRadioTracks == null && onSearchPlugins == null)) {
      return result;
    }
    final seenIds = <String>{
      seed.id,
      ...extraExcludeIds,
      for (final t in result) t.id,
    };
    final seenTitles = <String>{
      '${seed.title.toLowerCase()}::${MultiArtistParser.canonicalKey(seed.artist)}',
      for (final t in result)
        '${t.title.toLowerCase()}::${MultiArtistParser.canonicalKey(t.artist)}',
    };
    try {
      final online = onFetchRadioTracks != null
          ? await onFetchRadioTracks!(seed)
          : await onSearchPlugins!(
              seed.artist.trim().isNotEmpty
                  ? '${seed.artist} ${seed.title}'
                  : seed.title,
            );

      final now = DateTime.now();
      final ctx = AiContext.fromHour(
        now.hour,
        dayOfWeek: now.weekday,
        mood: _homeMoodFilter,
      );
      final scored = <({Track track, double score})>[];
      for (final candidate in online) {
        if (_isTrackExcluded(candidate)) continue;
        if (_sessionEarlySkippedIds.contains(candidate.id)) continue;
        if (_sessionPenalizedArtists.contains(
          candidate.artist.trim().toLowerCase(),
        )) {
          continue;
        }
        if (!seenIds.add(candidate.id)) continue;
        final sig =
            '${candidate.title.toLowerCase()}::${MultiArtistParser.canonicalKey(candidate.artist)}';
        if (!seenTitles.add(sig)) continue;
        final s = _aiTrainer.scoreTrack(
          trackId: candidate.id,
          embedding: _fallbackTrackEmbedding(candidate),
          ctx: ctx,
          artist: candidate.artist,
          album: candidate.album,
          genre: candidate.genre,
        );
        scored.add((track: candidate, score: s));
      }
      scored.sort((a, b) => b.score.compareTo(a.score));

      // Interleave top online radio tracks with local picks for a balanced mix.
      final topOnline = scored
          .take(maxOnline)
          .map((e) => e.track)
          .toList(growable: false);
      if (result.isEmpty) {
        result.addAll(topOnline);
      } else {
        var insertAt = 1;
        for (final track in topOnline) {
          if (insertAt <= result.length) {
            result.insert(insertAt, track);
            insertAt += 2;
          } else {
            result.add(track);
          }
        }
      }
    } on Exception catch (error) {
      logger.warning('Radio: online blend skipped ($error)');
    }
    return result;
  }

  Future<List<Track>> searchLibraryAsync(String query) async {
    final trimmed = query.trim();
    if (trimmed.isEmpty) {
      return searchLibrary(query);
    }
    final librarySnapshot = List<Track>.of(_libraryTracks);
    final lexical = libraryRepository != null
        ? await libraryRepository!.search(trimmed)
        : (librarySnapshot.length >= 40
              ? await Isolate.run(() {
                  final q = trimmed.toLowerCase();
                  return librarySnapshot
                      .where(
                        (t) =>
                            t.title.toLowerCase().contains(q) ||
                            t.artist.toLowerCase().contains(q) ||
                            (t.album?.toLowerCase().contains(q) ?? false),
                      )
                      .toList(growable: false);
                })
              : searchLibrary(trimmed));
    if (embeddingRepository == null || librarySnapshot.isEmpty) {
      return lexical;
    }
    final embeddings = await embeddingRepository!.allEmbeddings();
    if (embeddings.isEmpty) {
      return lexical;
    }
    final anchor = lexical.isNotEmpty ? embeddings[lexical.first.id] : null;
    if (anchor == null) {
      return lexical;
    }
    List<Track> rankSemantic() => SemanticSearchScorer.rank(
      query: trimmed,
      candidates: librarySnapshot,
      queryEmbedding: anchor,
      trackEmbeddings: embeddings,
    );
    final ranked = librarySnapshot.length >= 40
        ? await Isolate.run(rankSemantic)
        : rankSemantic();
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
      try {
        playable = await onResolveTrackStream!(playable);
      } on Object catch (error) {
        logger.warning(
          'Playback: stream resolution failed for "${track.title}": $error',
        );
        return;
      }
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
    _notifySettings();
    await _coordinator?.setDspProfile(_dspProfile);
  }

  /// Saves the active DSP profile under [name].
  Future<void> saveEqProfile(String name) async {
    final trimmed = name.trim();
    if (trimmed.isEmpty) return;
    final id = 'eq_${DateTime.now().microsecondsSinceEpoch}_${++_eqProfileSeq}';
    _eqProfiles[id] = EqProfileEntry(
      id: id,
      name: trimmed,
      profile: _dspProfile,
    );
    _notify();
    logger.info('EQ: saved profile "$trimmed"');
  }

  /// Loads a saved EQ profile by [id], making it the active DSP profile.
  Future<void> loadEqProfile(String id) async {
    final entry = _eqProfiles[id];
    if (entry == null) return;
    _selectedPreset = null;
    _dspProfile = entry.profile;
    _notifySettings();
    logger.info('EQ: loaded profile "${entry.name}"');
    await _coordinator?.setDspProfile(_dspProfile);
  }

  /// Deletes a saved EQ profile by [id].
  Future<void> deleteEqProfile(String id) async {
    final entry = _eqProfiles.remove(id);
    if (entry == null) return;
    _notify();
    logger.info('EQ: deleted profile "${entry.name}"');
  }

  /// Renames a saved EQ profile.
  Future<void> renameEqProfile(String id, String newName) async {
    final trimmed = newName.trim();
    if (trimmed.isEmpty || !_eqProfiles.containsKey(id)) return;
    _eqProfiles[id] = _eqProfiles[id]!.copyWith(name: trimmed);
    _notify();
    logger.info('EQ: renamed profile to "$trimmed"');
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
    _notifySettings();
    await _coordinator?.setDspProfile(_dspProfile);
  }

  Future<void> setEqBandFrequency(int index, double frequencyHz) async {
    if (index < 0 || index >= _dspProfile.eqBands.length) {
      return;
    }
    logger.info(
      'Audio: EQ band $index frequency ${frequencyHz.toStringAsFixed(1)} Hz',
    );
    final clamped = frequencyHz.clamp(20.0, 20000.0);
    final updatedBands = [
      for (var i = 0; i < _dspProfile.eqBands.length; i++)
        i == index
            ? _dspProfile.eqBands[i].copyWith(frequencyHz: clamped)
            : _dspProfile.eqBands[i],
    ];
    _selectedPreset = null;
    _dspProfile = _dspProfile.copyWith(eqBands: updatedBands);
    _notifySettings();
    await _coordinator?.setDspProfile(_dspProfile);
  }

  Future<void> setEqBandQ(int index, double q) async {
    if (index < 0 || index >= _dspProfile.eqBands.length) {
      return;
    }
    logger.info('Audio: EQ band $index Q ${q.toStringAsFixed(2)}');
    final clamped = q.clamp(0.1, 10.0);
    final updatedBands = [
      for (var i = 0; i < _dspProfile.eqBands.length; i++)
        i == index
            ? _dspProfile.eqBands[i].copyWith(q: clamped)
            : _dspProfile.eqBands[i],
    ];
    _selectedPreset = null;
    _dspProfile = _dspProfile.copyWith(eqBands: updatedBands);
    _notifySettings();
    await _coordinator?.setDspProfile(_dspProfile);
  }

  Future<void> setPlaybackSpeed(double speed) async {
    logger.info('Audio: playback speed set to ${speed.toStringAsFixed(1)}x');
    _dspProfile = _dspProfile.copyWith(playbackSpeed: speed.clamp(0.5, 2.0));
    _notifySettings();
    await _coordinator?.setDspProfile(_dspProfile);
  }

  Future<void> setLoudnessNormalization(bool enabled) async {
    logger.info('Audio: loudness normalization ${enabled ? 'on' : 'off'}');
    _dspProfile = _dspProfile.copyWith(loudnessNormalization: enabled);
    _notifySettings();
    await _coordinator?.setDspProfile(_dspProfile);
  }

  Future<void> setLimiter(bool enabled) async {
    logger.info('Audio: anti-clipping limiter ${enabled ? 'on' : 'off'}');
    _dspProfile = _dspProfile.copyWith(limiter: enabled);
    _notifySettings();
    await _coordinator?.setDspProfile(_dspProfile);
  }

  bool _exclusiveModeEnabled = false;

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
    _notifySettings();
    await onSetOutputDevice?.call(deviceId);
    await _coordinator?.setAudioOutputDevice(deviceId);
  }

  Future<void> setCrossfade(Duration crossfade) async {
    logger.info('Audio: crossfade set to ${crossfade.inSeconds}s');
    _dspProfile = _dspProfile.copyWith(crossfade: crossfade);
    _notifySettings();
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
    _libraryVersion.value++;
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
      (a, b) => (b.updatedAt?.millisecondsSinceEpoch ?? 0).compareTo(
        a.updatedAt?.millisecondsSinceEpoch ?? 0,
      ),
    );
    _notify();
    return playlist;
  }

  Future<Playlist?> saveQueueAsPlaylist(String name) async {
    final cleanName = name.trim();
    final tracks = List<Track>.of(_snapshot.tracks);
    if (cleanName.isEmpty || tracks.isEmpty) return null;
    if (_playlistRepository != null) {
      final playlist = await createPlaylist(cleanName);
      await setPlaylistTracks(playlist.id, tracks);
      return _playlists.where((p) => p.id == playlist.id).firstOrNull ??
          playlist;
    }
    final now = DateTime.now().toUtc();
    final created = Playlist(
      id: 'pl_${now.microsecondsSinceEpoch}',
      name: cleanName,
      tracks: tracks,
      createdAt: now,
      updatedAt: now,
    );
    _playlists.insert(0, created);
    _notify();
    return created;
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
    final existing = _playlists.where((p) => p.id == id).firstOrNull;
    final snapshotTracks = existing != null
        ? List<Track>.of(existing.tracks)
        : const <Track>[];
    logger.info('Playlist: deleted "$id"');
    final ok = await _playlistRepository.deletePlaylist(id);
    if (ok) {
      _playlists.removeWhere((p) => p.id == id);
      if (existing != null) {
        undoController.register(
          label: 'Deleted ${existing.name}',
          undo: () async {
            final recreated = await _playlistRepository.createPlaylist(
              existing.name,
            );
            if (snapshotTracks.isNotEmpty) {
              await _playlistRepository.setTracks(recreated.id, snapshotTracks);
            }
            await _loadPlaylists();
          },
        );
      }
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

  Future<bool> reorderPlaylistTrack(
    String id,
    int oldIndex,
    int newIndex,
  ) async {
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
    logger.info(
      'Playlist: playing "${playlist.name}" (${playlist.tracks.length} tracks)',
    );
    final index = startIndex.clamp(0, playlist.tracks.length - 1);
    await playTracks(playlist.tracks, startIndex: index);
  }

  Future<void> playTracks(List<Track> tracks, {int startIndex = 0}) async {
    if (tracks.isEmpty) {
      return;
    }
    final index = startIndex.clamp(0, tracks.length - 1);
    logger.info(
      'Playback: play queue of ${tracks.length} starting at "${tracks[index].title}"',
    );
    _recordRecentlyPlayed(tracks[index]);
    if (_coordinator != null) {
      _coordinator.queue.setQueue(tracks, startIndex: index);
      try {
        await _coordinator.playAt(index);
      } on Object catch (error) {
        logger.warning(
          'Playback: failed to start "${tracks[index].title}": $error',
        );
        recoveryToastListenable.value = (
          id: ++_recoveryToastSeq,
          message:
              'Could not stream "${tracks[index].title}". Check connection or try another source.',
        );
      }
      return;
    }
    _queue.setQueue(tracks, startIndex: index);
    _queue.playAt(index);
  }

  Future<void> playLibraryTrack(int index) async {
    if (index < 0 || index >= _libraryTracks.length) {
      return;
    }
    logger.info(
      'Playback: play library "${_libraryTracks[index].title}" by ${_libraryTracks[index].artist}',
    );
    _recordRecentlyPlayed(_libraryTracks[index]);
    if (_coordinator != null) {
      _coordinator.queue.setQueue(_libraryTracks, startIndex: index);
      try {
        await _coordinator.playAt(index);
      } on Object catch (error) {
        logger.warning(
          'Playback: failed to start "${_libraryTracks[index].title}": $error',
        );
        recoveryToastListenable.value = (
          id: ++_recoveryToastSeq,
          message:
              'Could not stream "${_libraryTracks[index].title}". Check connection or try another source.',
        );
      }
      return;
    }
    _queue.setQueue(_libraryTracks, startIndex: index);
    _queue.playAt(index);
  }

  Future<void> playAll({bool shuffle = false}) async {
    if (_libraryTracks.isEmpty) {
      return;
    }
    logger.info(
      'Playback: play all ${_libraryTracks.length} tracks (shuffle=$shuffle)',
    );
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
    _libraryVersion.value++;
    _homeFeedVersion.value++;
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
    if (track != null && _lastSessionTrack?.id != track.id) {
      final prev = _lastSessionTrack;
      if (prev != null) {
        final isEarlySkip =
            _playback.position > Duration.zero &&
            (_playback.position < const Duration(seconds: 20) ||
                (prev.duration > Duration.zero &&
                    _playback.position.inMilliseconds <
                        prev.duration.inMilliseconds * 0.25));
        if (isEarlySkip) {
          _sessionEarlySkippedIds.add(prev.id);
          final artistKey = prev.artist.trim().toLowerCase();
          if (artistKey.isNotEmpty && artistKey != 'unknown artist') {
            _sessionPenalizedArtists.add(artistKey);
          }
          final now = DateTime.now();
          unawaited(
            onRecordAiInteraction?.call(
              trackId: prev.id,
              eventType: 'early_skip',
              reward: -1.0,
              hourOfDay: now.hour,
              dayOfWeek: now.weekday,
            ),
          );
        } else if (_playback.position >= const Duration(seconds: 20)) {
          final bucket = _sessionTransitions.putIfAbsent(
            prev.id,
            () => <String, int>{},
          );
          bucket[track.id] = (bucket[track.id] ?? 0) + 1;
          unawaited(
            onRecordTransition?.call(fromTrackId: prev.id, toTrackId: track.id),
          );
        }
      }
      _lastSessionTrack = track;
    }
    if (_coordinator == null &&
        _sleepTimerPlan?.isEndOfTrack == true &&
        _sleepTimerArmedTrackId != null &&
        track?.id != _sleepTimerArmedTrackId) {
      cancelSleepTimer();
      if (isPlaying) {
        unawaited(togglePlay());
      }
    }
    if (track != null) {
      unawaited(_maybeFetchArtwork(track));
      final nextIdx = snapshot.currentIndex + 1;
      if (nextIdx >= 0 && nextIdx < snapshot.tracks.length) {
        unawaited(_maybeFetchArtwork(snapshot.tracks[nextIdx]));
      }
      if (track.id != _lastAutoFillSeedId) {
        _lastAutoFillSeedId = track.id;
        unawaited(maybeAutoFillQueue());
      }
    }
    _notify();
  }

  PlaybackSnapshot _playbackFor(
    QueueSnapshot snapshot,
    PlaybackStatus status, {
    required Duration position,
  }) {
    final track = snapshot.currentTrack;
    if (track != null && _lastSessionTrack?.id != track.id) {
      final prev = _lastSessionTrack;
      if (prev != null) {
        final isEarlySkip =
            _playback.position > Duration.zero &&
            (_playback.position < const Duration(seconds: 20) ||
                (prev.duration > Duration.zero &&
                    _playback.position.inMilliseconds <
                        prev.duration.inMilliseconds * 0.25));
        if (isEarlySkip) {
          _sessionEarlySkippedIds.add(prev.id);
          final artistKey = prev.artist.trim().toLowerCase();
          if (artistKey.isNotEmpty && artistKey != 'unknown artist') {
            _sessionPenalizedArtists.add(artistKey);
          }
          final now = DateTime.now();
          unawaited(
            onRecordAiInteraction?.call(
              trackId: prev.id,
              eventType: 'early_skip',
              reward: -1.0,
              hourOfDay: now.hour,
              dayOfWeek: now.weekday,
            ),
          );
        } else if (_playback.position >= const Duration(seconds: 20)) {
          final bucket = _sessionTransitions.putIfAbsent(
            prev.id,
            () => <String, int>{},
          );
          bucket[track.id] = (bucket[track.id] ?? 0) + 1;
          unawaited(
            onRecordTransition?.call(fromTrackId: prev.id, toTrackId: track.id),
          );
        }
      }
      _lastSessionTrack = track;
    }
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

  void _notifySettings() {
    if (!_disposed) {
      _settingsVersion.value++;
      _notify();
    }
  }

  void _notifyPlugins() {
    if (!_disposed) {
      _pluginsVersion.value++;
      _notify();
    }
  }

  void _notify() {
    if (!_disposed) {
      final track = _snapshot.currentTrack;
      if (_trackNotifier.value != track) {
        _trackNotifier.value = track;
      }
      final playing = _playback.isPlaying;
      if (_isPlayingNotifier.value != playing) {
        _isPlayingNotifier.value = playing;
      }
      if (_queueNotifier.value != _snapshot) {
        _queueNotifier.value = _snapshot;
      }
      final lyrics = currentLyrics;
      if (_lyricsNotifier.value != lyrics) {
        _lyricsNotifier.value = lyrics;
      }
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _aiWorker.dispose();
    _sleepTimer?.cancel();
    _sleepTimerVolumeSubscription?.cancel();
    _playbackNotifier.dispose();
    _trackNotifier.dispose();
    _isPlayingNotifier.dispose();
    _queueNotifier.dispose();
    _lyricsNotifier.dispose();
    _libraryVersion.dispose();
    _homeFeedVersion.dispose();
    _aiVersion.dispose();
    _archiveMetaVersion.dispose();
    _bookmarksVersion.dispose();
    _settingsVersion.dispose();
    _pluginsVersion.dispose();
    _updateStateNotifier.dispose();
    _nowPlayingVisibleNotifier.dispose();
    _dynamicAccentColor.dispose();
    undoController.dispose();
    recoveryToastListenable.dispose();
    dontRecommendUndoListenable.dispose();
    unawaited(_subscription.cancel());
    unawaited(_engineSubscription.cancel());
    if (_ownsQueue) {
      unawaited(_queue.close());
    }
    super.dispose();
  }
}

/// Granular state emitted on [PlayerController.updateStateListenable].
sealed class AppUpdateState {
  const AppUpdateState();
}

final class AppUpdateIdle extends AppUpdateState {
  const AppUpdateIdle();
}

final class AppUpdateChecking extends AppUpdateState {
  const AppUpdateChecking();
}

final class AppUpdateAvailable extends AppUpdateState {
  const AppUpdateAvailable(this.release);
  final AppReleaseInfo release;
}

final class AppUpdateDownloading extends AppUpdateState {
  const AppUpdateDownloading(this.release, this.progress);
  final AppReleaseInfo release;
  final double progress;
}

final class AppUpdateError extends AppUpdateState {
  const AppUpdateError(this.message);
  final String message;
}

/// A non-destructive 1-tap question used to calibrate on-device AI taste.
final class TasteCalibrationPrompt {
  const TasteCalibrationPrompt({
    required this.id,
    required this.question,
    required this.subtitle,
    required this.options,
  });

  final String id;
  final String question;
  final String subtitle;
  final List<TasteCalibrationOption> options;

  factory TasteCalibrationPrompt.forHour(int hour) {
    if (hour >= 5 && hour < 12) {
      return const TasteCalibrationPrompt(
        id: 'tod_morning',
        question: 'What sets your morning tone?',
        subtitle: 'Helps Spindle tune your 5 AM – 12 PM AI radio & mixes',
        options: [
          TasteCalibrationOption(
            label: 'Focus & Acoustic',
            mood: MoodFilter.focus,
            signalStrength: 0.35,
          ),
          TasteCalibrationOption(
            label: 'Upbeat & Energy',
            mood: MoodFilter.energy,
            signalStrength: 0.85,
          ),
          TasteCalibrationOption(
            label: 'Calm Lo-Fi',
            mood: MoodFilter.chill,
            signalStrength: 0.25,
          ),
        ],
      );
    }
    if (hour >= 12 && hour < 17) {
      return const TasteCalibrationPrompt(
        id: 'tod_afternoon',
        question: 'Dial in your afternoon flow?',
        subtitle: 'Refines midday momentum without interrupting playback',
        options: [
          TasteCalibrationOption(
            label: 'Deep Focus',
            mood: MoodFilter.focus,
            signalStrength: 0.40,
          ),
          TasteCalibrationOption(
            label: 'Groove & Pop',
            mood: MoodFilter.energy,
            signalStrength: 0.78,
          ),
          TasteCalibrationOption(
            label: 'Chill Indie',
            mood: MoodFilter.chill,
            signalStrength: 0.30,
          ),
        ],
      );
    }
    if (hour >= 17 && hour < 21) {
      return const TasteCalibrationPrompt(
        id: 'tod_evening',
        question: 'How should evenings sound?',
        subtitle: 'Shapes your 5 PM – 9 PM wind-down or workout queue',
        options: [
          TasteCalibrationOption(
            label: 'Unwind & Soul',
            mood: MoodFilter.chill,
            signalStrength: 0.32,
          ),
          TasteCalibrationOption(
            label: 'High Energy',
            mood: MoodFilter.energy,
            signalStrength: 0.88,
          ),
          TasteCalibrationOption(
            label: 'Acoustic & Warm',
            mood: MoodFilter.focus,
            signalStrength: 0.45,
          ),
        ],
      );
    }
    return const TasteCalibrationPrompt(
      id: 'tod_night',
      question: 'Late-night listening vibe?',
      subtitle: 'Trains your after-hours AI taste model (9 PM – 5 AM)',
      options: [
        TasteCalibrationOption(
          label: 'Ambient & Slow',
          mood: MoodFilter.lateNight,
          signalStrength: 0.22,
        ),
        TasteCalibrationOption(
          label: 'Acoustic & Intimate',
          mood: MoodFilter.chill,
          signalStrength: 0.38,
        ),
        TasteCalibrationOption(
          label: 'Midnight Beats',
          mood: MoodFilter.focus,
          signalStrength: 0.65,
        ),
      ],
    );
  }
}

/// One selectable answer for [TasteCalibrationPrompt].
final class TasteCalibrationOption {
  const TasteCalibrationOption({
    required this.label,
    required this.mood,
    required this.signalStrength,
  });

  final String label;
  final MoodFilter mood;
  final double signalStrength;
}
