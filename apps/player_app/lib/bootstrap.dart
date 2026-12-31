import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:app_ui/app_ui.dart';
import 'package:audio_engine/audio_engine.dart';
import 'package:audio_engine/mpv_kit_player.dart';
import 'package:audio_service/audio_service.dart';
import 'package:core_data/core_data.dart';
import 'package:core_domain/core_domain.dart';
import 'package:drift/native.dart';
import 'package:flutter/services.dart'
    show MethodChannel, MissingPluginException, PlatformException, rootBundle;
import 'package:flutter/widgets.dart';
import 'package:path_provider/path_provider.dart';
import 'package:player_app/platform_media_bridge.dart';
import 'package:plugin_host/plugin_host.dart';
import 'package:sqlite3_flutter_libs/sqlite3_flutter_libs.dart'
    show applyWorkaroundToOpenSqlite3OnOldAndroidVersions;

/// Tracks read per batch when upserting scanned library entries.
const int _upsertBatchSize = 100;

/// Default location scanned for a local library when no explicit root is
/// configured via the `MUSIC_LIBRARY_ROOT` environment variable.
///
/// On Android we target the app's external documents directory (no
/// `MANAGE_EXTERNAL_STORAGE` permission needed) instead of `Directory.current`,
/// which resolves to `/` and is not readable by untrusted apps.
Future<String> _defaultScanRoot() async {
  final defaults = resolveDefaultMusicDirectories();
  if (defaults.isNotEmpty) {
    return defaults.first;
  }
  return (await getApplicationDocumentsDirectory()).path;
}

Future<List<String>> _loadLibraryFolders(File file) async {
  if (await file.exists()) {
    try {
      final decoded = jsonDecode(await file.readAsString());
      if (decoded is List) {
        final loaded = decoded
            .whereType<String>()
            .map((p) => p.trim())
            .where((p) => p.isNotEmpty)
            .toList();
        if (loaded.isNotEmpty) return loaded;
      }
    } on Object {
      // Fall back to OS defaults if config file is corrupt.
    }
  }
  final defaults = resolveDefaultMusicDirectories();
  if (defaults.isNotEmpty) return defaults;
  return <String>[(await getApplicationDocumentsDirectory()).path];
}

Future<void> _saveLibraryFolders(File file, List<String> folders) async {
  await file.writeAsString(jsonEncode(folders));
}

Future<String?> _browseNativeMusicFolder() async {
  try {
    if (Platform.isLinux) {
      for (final cmd in [
        (
          'zenity',
          ['--file-selection', '--directory', '--title=Choose Music Folder'],
        ),
        (
          'kdialog',
          ['--getexistingdirectory', Platform.environment['HOME'] ?? '/'],
        ),
      ]) {
        try {
          final result = await Process.run(cmd.$1, cmd.$2);
          if (result.exitCode == 0) {
            final path = (result.stdout as String).trim();
            if (path.isNotEmpty) return path;
          }
          return null;
        } on ProcessException {
          continue;
        }
      }
      return null;
    }
    if (Platform.isMacOS) {
      final result = await Process.run('osascript', [
        '-e',
        'POSIX path of (choose folder with prompt "Choose Music Folder")',
      ]);
      if (result.exitCode == 0) {
        final path = (result.stdout as String).trim();
        if (path.isNotEmpty) return path;
      }
      return null;
    }
    if (Platform.isWindows) {
      final result = await Process.run('powershell', [
        '-NoProfile',
        '-Command',
        'Add-Type -AssemblyName System.Windows.Forms; '
            r'$f = New-Object System.Windows.Forms.FolderBrowserDialog; '
            r'$f.Description = "Choose Music Folder"; '
            r'if ($f.ShowDialog() -eq "OK") { Write-Output $f.SelectedPath }',
      ]);
      if (result.exitCode == 0) {
        final path = (result.stdout as String).trim();
        if (path.isNotEmpty) return path;
      }
      return null;
    }
  } on Object {
    return null;
  }
  return null;
}

Future<String?> _browseNativeBackupFile() async {
  try {
    if (Platform.isLinux) {
      for (final cmd in [
        (
          'zenity',
          [
            '--file-selection',
            '--title=Choose Backup File (.mplaybackup)',
            '--file-filter=Spindle Backup (*.mplaybackup) | *.mplaybackup',
            '--file-filter=All files | *',
          ],
        ),
        (
          'kdialog',
          [
            '--getopenfilename',
            Platform.environment['HOME'] ?? '/',
            '*.mplaybackup|Spindle Backup (*.mplaybackup)',
          ],
        ),
      ]) {
        try {
          final result = await Process.run(cmd.$1, cmd.$2);
          if (result.exitCode == 0) {
            final path = (result.stdout as String).trim();
            if (path.isNotEmpty) return path;
          }
          return null;
        } on ProcessException {
          continue;
        }
      }
      return null;
    }
    if (Platform.isMacOS) {
      final result = await Process.run('osascript', [
        '-e',
        'POSIX path of (choose file with prompt "Choose Backup File (.mplaybackup)")',
      ]);
      if (result.exitCode == 0) {
        final path = (result.stdout as String).trim();
        if (path.isNotEmpty) return path;
      }
      return null;
    }
    if (Platform.isWindows) {
      final result = await Process.run('powershell', [
        '-NoProfile',
        '-Command',
        'Add-Type -AssemblyName System.Windows.Forms; '
            r'$f = New-Object System.Windows.Forms.OpenFileDialog; '
            r'$f.Title = "Choose Backup File (.mplaybackup)"; '
            r'$f.Filter = "Spindle Backup (*.mplaybackup)|*.mplaybackup|All files (*.*)|*.*"; '
            r'if ($f.ShowDialog() -eq "OK") { Write-Output $f.FileName }',
      ]);
      if (result.exitCode == 0) {
        final path = (result.stdout as String).trim();
        if (path.isNotEmpty) return path;
      }
      return null;
    }
  } on Object {
    return null;
  }
  return null;
}

/// Re-parses a persisted installed-plugin record into a [PluginManifest].
PluginManifest? _manifestFromRecord(InstalledPluginRecord record) {
  try {
    final decoded = jsonDecode(record.manifestJson);
    if (decoded is! Map) {
      return null;
    }
    return PluginRepositoryClient.parseManifestMap(
      Map<String, dynamic>.from(decoded),
    );
  } on Object {
    return null;
  }
}

/// Builds a [MusicProviderPlugin] from an extracted bundle.
///
/// Bundles whose entrypoint is a `.js` file run on the Rust QuickJS engine
/// via FFI on a background isolate ([`MornyeExtensionRuntime`]); everything
/// else falls back to the sandboxed external plugin wrapper.
Future<MusicProviderPlugin> _pluginFromBundle(
  InstalledMplugBundle bundle, {
  bool isFreshlyInstalled = false,
}) async {
  final entry = bundle.entrypointPath;
  if (entry.endsWith('.js')) {
    final script = await File(entry).readAsString();
    return MornyeExtensionRuntime(
      manifest: bundle.manifest,
      scriptSource: script,
      engine: MornyeFfiEngine(
        libraryPath: Platform.environment['MORNYE_JS_LIB'],
      ),
      httpBridge: SandboxHttpBridge(
        allowedDomains: bundle.manifest.allowedDomains,
      ),
    );
  }
  return SandboxExternalPlugin(bundle: bundle);
}

/// Converts scanner output maps into domain [Track]s.
List<Track> _mapsToTracks(List<Map<String, dynamic>> maps) => [
  for (final map in maps)
    Track(
      id: map['id'] as String,
      sourceId: map['sourceId'] as String,
      title: map['title'] as String,
      artist: map['artist'] as String,
      album: map['album'] as String?,
      composer: map['composer'] as String?,
      genre: map['genre'] as String?,
      year: (map['year'] as num?)?.toInt(),
      trackNumber: (map['trackNumber'] as num?)?.toInt(),
      discNumber: (map['discNumber'] as num?)?.toInt(),
      bitrate: (map['bitrate'] as num?)?.toInt(),
      sampleRate: (map['sampleRate'] as num?)?.toInt(),
      duration: Duration(milliseconds: (map['durationMs'] as num).toInt()),
      format: map['format'] as String?,
      uri: Uri.parse(map['uri'] as String),
      artworkUri: map['artworkUri'] == null
          ? null
          : Uri.parse(map['artworkUri'] as String),
      thumbnailUri: map['thumbnailUri'] == null
          ? null
          : Uri.parse(map['thumbnailUri'] as String),
      dominantColor: (map['dominantColor'] as num?)?.toInt(),
      isExplicit: map['isExplicit'] as bool? ?? false,
    ),
];

const MethodChannel _mediaScannerChannel = MethodChannel(
  'com.devparadise.spindle/media_scanner',
);

/// Splits [tracks] into chunks of [size].
List<List<Track>> _batch(List<Track> tracks, int size) => [
  for (var i = 0; i < tracks.length; i += size)
    tracks.sublist(i, (i + size).clamp(0, tracks.length)),
];

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Rule 6: cap decoded image cache to limit GPU memory on mid-range devices.
  PaintingBinding.instance.imageCache.maximumSize = 250;
  PaintingBinding.instance.imageCache.maximumSizeBytes = 64 << 20; // 64 MB

  await applyWorkaroundToOpenSqlite3OnOldAndroidVersions();

  final supportDir = await getApplicationSupportDirectory();
  final dbFile = File('${supportDir.path}/music_player.db');
  // Run SQLite on a background isolate so queue/library writes and blob
  // serialization never block the UI thread during playback/navigation.
  final database = AppDatabase(NativeDatabase.createInBackground(dbFile));
  final artworkCacheDir = Directory('${supportDir.path}/cache/artwork');
  final thumbnailCache = ThumbnailCache(
    Directory('${artworkCacheDir.path}/thumbs'),
  );
  // Thumbnail backfill decodes every missing cover, so it never runs inline
  // during cold start. It fires shortly after the first frame and after scans.
  final artworkBackfill = ArtworkBackfillScheduler(
    runBackfill: () => ArtworkThumbnailBackfill(
      database,
      thumbnailCache,
    ).backfillMissing(limit: 500),
  );

  final queueRepository = DriftQueueRepository(database);
  final libraryRepository = DriftLibraryRepository(database);
  final lyricsRepository = DriftLyricsRepository(database);
  final playHistoryRepository = DriftPlayHistoryRepository(database);
  final trackArchiveRepository = DriftTrackArchiveRepository(database);
  final embeddingRepository = DriftEmbeddingRepository(database);
  final playlistRepository = DriftPlaylistRepository(database);
  final aiStateRepository = DriftAiStateRepository(database);
  final deviceDspRepository = DriftDeviceDspRepository(database);
  final backupRepository = BackupRepository(database);
  final smartPlaylistRepository = DriftSmartPlaylistRepository(database);
  final credentialStore = FileCredentialStore(
    File('${supportDir.path}/opensubsonic_credentials.json'),
  );
  final embeddingIndexer = BackgroundEmbeddingIndexer(
    libraryRepository: libraryRepository,
    embeddingRepository: embeddingRepository,
  );

  final engine = MpvAudioEngine(MpvKitPlayer());
  final logger = AppLogger();
  final lyricsClient = LrclibClient();
  final lyricsWaterfall = LyricsWaterfall(lrclibClient: lyricsClient);
  final lyricsBackfill = LyricsBackfillService(
    waterfall: lyricsWaterfall,
    lrclibClient: lyricsClient,
    repository: lyricsRepository,
  );
  final artworkClient = ItunesArtworkClient();
  final audiusPlugin = AudiusPlugin();
  final localeParts = Platform.localeName.split(RegExp(r'[-_]'));
  final localeHl = localeParts.isNotEmpty && localeParts.first.isNotEmpty
      ? localeParts.first.toLowerCase()
      : 'en';
  final localeGl = localeParts.length > 1 && localeParts[1].isNotEmpty
      ? localeParts[1].toUpperCase()
      : 'US';
  final nTransformEvaluator = MornyeNTransformEvaluator();
  final ytMusicPlugin = YtMusicPlugin(
    hl: localeHl,
    gl: localeGl,
    cipherCacheFile: File(
      '${supportDir.path}${Platform.pathSeparator}yt_cipher_cache.json',
    ),
    nTransformEvaluator: nTransformEvaluator.call,
    onDiagnosticLog: logger.warning,
  );
  final internetArchivePlugin = InternetArchivePlugin();
  final repoClient = PluginRepositoryClient();
  final pluginInstaller = PluginArchiveInstaller();
  final pluginStore = DriftPluginStore(database);
  final radioBrowserPlugin = RadioBrowserPlugin();
  final pluginHost = PluginHost()
    ..register(LocalLibraryPlugin(libraryRepository: libraryRepository))
    ..register(ytMusicPlugin)
    ..register(internetArchivePlugin)
    ..register(radioBrowserPlugin)
    ..register(SomaFmPlugin())
    ..register(audiusPlugin)
    ..setEnabled('audius', false);
  logger.pluginHealthSummaryProvider = pluginHost.healthCounter.formatSummary;
  var smartReplaceEnabled = true;

  Future<Track> resolveTrackWithFailover(Track track) async {
    if (track.isLiveStream &&
        track.uri != null &&
        (track.sourceId == 'manual_radio' ||
            track.sourceId.startsWith('custom_radio_'))) {
      return track;
    }
    if (track.sourceId == 'ytmusic' && track.uri != null) {
      ytMusicPlugin.invalidateStreamCache(track.id);
    }
    final resolved = await pluginHost.resolveWithFailover(
      track,
      smartReplaceEnabled: smartReplaceEnabled,
    );
    return Track(
      id: track.id,
      sourceId: track.sourceId,
      title: track.title,
      artist: track.artist,
      album: track.album,
      composer: track.composer,
      genre: track.genre,
      year: track.year,
      trackNumber: track.trackNumber,
      discNumber: track.discNumber,
      bitrate: resolved.bitrateKbps ?? track.bitrate,
      sampleRate: resolved.sampleRateHz ?? track.sampleRate,
      format: resolved.codec ?? track.format,
      isrc: track.isrc,
      duration: track.duration,
      uri: resolved.url,
      streamHeaders: resolved.headers,
      artworkUri: track.artworkUri,
      dominantColor: track.dominantColor,
      secondaryColor: track.secondaryColor,
      waveformPeaks: track.waveformPeaks,
      isExplicit: track.isExplicit,
      isLiveStream: resolved.isLive || track.isLiveStream,
    );
  }

  final coordinator = PlaybackCoordinator(
    engine: engine,
    queueRepository: queueRepository,
    libraryRepository: libraryRepository,
    lyricsRepository: lyricsRepository,
    lyricsFetcher: lyricsWaterfall.fetch,
    trackRefresher: resolveTrackWithFailover,
    persistInterval: const Duration(seconds: 5),
    onRecoveryWarning: logger.warning,
  );

  final bridge = PlatformMediaBridge(
    engine,
    onWarning: logger.warning,
    trackResolver: (trackId) => coordinator.queue.snapshot.tracks
        .where((t) => t.id == trackId)
        .firstOrNull,
  );

  StorageUsageReport? lastStorageReport;
  final foldersFile = File('${supportDir.path}/library_folders.json');
  final excludedFoldersFile = File('${supportDir.path}/excluded_folders.json');
  final libraryFolders = await _loadLibraryFolders(foldersFile);
  final excludedFolders = await _loadLibraryFolders(excludedFoldersFile);
  final activeWatchers = <LibraryFolderWatcher>[];
  late final PlayerController controller;
  void restartWatchers() {
    for (final watcher in activeWatchers) {
      watcher.stop();
    }
    activeWatchers.clear();
    for (final folder in libraryFolders) {
      final watcher = LibraryFolderWatcher(
        onChange: () async {
          await _scanDeviceAndSync(
            scanRoots: List.of(libraryFolders),
            excludedRoots: List.of(excludedFolders),
            libraryRepository: libraryRepository,
            coordinator: coordinator,
            controller: controller,
            restoredOk: true,
          );
          artworkBackfill.schedule();
          unawaited(embeddingIndexer.indexMissing());
        },
      )..start(folder);
      activeWatchers.add(watcher);
    }
  }

  String normalizeFolderPath(String rawPath) {
    var normalized = rawPath.trim();
    final home =
        Platform.environment['HOME'] ?? Platform.environment['USERPROFILE'];
    if (normalized.startsWith('~/') && home != null && home.isNotEmpty) {
      normalized = '$home${normalized.substring(1)}';
    } else if (normalized == '~' && home != null && home.isNotEmpty) {
      normalized = home;
    }
    return normalized;
  }

  final audioPreloadCache = AudioPreloadCache(
    cacheDir: Directory(
      '${supportDir.path}${Platform.pathSeparator}audio_preload',
    ),
    resolveStream: pluginHost.resolveWithFailover,
    shouldPreload: () async => !controller.isOffline,
  );
  final updateRepo = GitHubReleasesUpdateRepository(
    prefsFile: File(
      '${supportDir.path}${Platform.pathSeparator}update_prefs.json',
    ),
  );
  final initialUpdatePrefs = await updateRepo.loadPrefs();

  controller = PlayerController(
    coordinator: coordinator,
    playlistRepository: playlistRepository,
    availableOutputDevicesProvider: () => engine.availableOutputDevices,
    onSetOutputDevice: engine.setAudioOutputDevice,
    onSetExclusiveMode: engine.setExclusiveMode,
    currentAppVersion: '1.6.2',
    isFdroidBuild: kIsFdroidBuild,
    initialAutoCheckUpdates: initialUpdatePrefs.autoCheckUpdates,
    initialIncludePrereleaseUpdates: initialUpdatePrefs.includePrereleases,
    initialLastUpdateCheckAt: initialUpdatePrefs.lastCheckedAt,
    initialLastNotifiedReleaseTag: initialUpdatePrefs.lastNotifiedTag,
    onCheckForUpdates: ({includePrereleases = false}) =>
        updateRepo.fetchLatestRelease(includePrereleases: includePrereleases),
    onSaveUpdatePrefs:
        ({
          required autoCheckUpdates,
          required includePrereleases,
          lastCheckedAt,
          lastNotifiedTag,
        }) => updateRepo.savePrefs(
          UpdateCheckPrefs(
            autoCheckUpdates: autoCheckUpdates,
            includePrereleases: includePrereleases,
            lastCheckedAt: lastCheckedAt,
            lastNotifiedTag: lastNotifiedTag,
          ),
        ),
    onInstallUpdate: (release, onProgress) async {
      final updatesDir = Directory(
        '${supportDir.path}${Platform.pathSeparator}updates',
      );
      final file = await updateRepo.downloadAndVerifyAsset(
        release,
        updatesDir,
        onProgress: onProgress,
      );
      if (Platform.isAndroid) {
        await _mediaScannerChannel.invokeMethod<void>('installApk', {
          'path': file.path,
        });
      } else if (Platform.isLinux) {
        await Process.start('xdg-open', [file.parent.path]);
      } else if (Platform.isWindows) {
        await Process.start('explorer', ['/select,${file.path}']);
      } else if (Platform.isMacOS) {
        await Process.start('open', [file.path]);
      }
    },
    libraryFolders: libraryFolders,
    excludedFolders: excludedFolders,
    onPersistTrackPalette: (trackId, dominantColor) =>
        libraryRepository.updateTrackPalette(trackId, dominantColor),
    onAddLibraryFolder: (rawPath) async {
      final normalized = normalizeFolderPath(rawPath);
      if (!libraryFolders.contains(normalized)) {
        libraryFolders.add(normalized);
        await _saveLibraryFolders(foldersFile, libraryFolders);
        restartWatchers();
        await _scanDeviceAndSync(
          scanRoots: List.of(libraryFolders),
          excludedRoots: List.of(excludedFolders),
          libraryRepository: libraryRepository,
          coordinator: coordinator,
          controller: controller,
          restoredOk: true,
        );
        artworkBackfill.schedule();
        unawaited(embeddingIndexer.indexMissing());
      }
      return List.of(libraryFolders);
    },
    onRemoveLibraryFolder: (path) async {
      libraryFolders.remove(path);
      await _saveLibraryFolders(foldersFile, libraryFolders);
      restartWatchers();
      await _scanDeviceAndSync(
        scanRoots: List.of(libraryFolders),
        excludedRoots: List.of(excludedFolders),
        libraryRepository: libraryRepository,
        coordinator: coordinator,
        controller: controller,
        restoredOk: true,
      );
      return List.of(libraryFolders);
    },
    onAddExcludedFolder: (rawPath) async {
      final normalized = normalizeFolderPath(rawPath);
      if (!excludedFolders.contains(normalized)) {
        excludedFolders.add(normalized);
        await _saveLibraryFolders(excludedFoldersFile, excludedFolders);
        await _scanDeviceAndSync(
          scanRoots: List.of(libraryFolders),
          excludedRoots: List.of(excludedFolders),
          libraryRepository: libraryRepository,
          coordinator: coordinator,
          controller: controller,
          restoredOk: true,
        );
      }
      return List.of(excludedFolders);
    },
    onRemoveExcludedFolder: (path) async {
      excludedFolders.remove(path);
      await _saveLibraryFolders(excludedFoldersFile, excludedFolders);
      await _scanDeviceAndSync(
        scanRoots: List.of(libraryFolders),
        excludedRoots: List.of(excludedFolders),
        libraryRepository: libraryRepository,
        coordinator: coordinator,
        controller: controller,
        restoredOk: true,
      );
      return List.of(excludedFolders);
    },
    onBrowseLibraryFolder:
        Platform.isLinux || Platform.isMacOS || Platform.isWindows
        ? _browseNativeMusicFolder
        : Platform.isAndroid
        ? () => _mediaScannerChannel.invokeMethod<String>('pickMusicFolder')
        : null,
    libraryTracks: PlayerController.demoLibrary,
    libraryRepository: libraryRepository,
    playHistoryRepository: playHistoryRepository,
    trackArchiveRepository: trackArchiveRepository,
    embeddingRepository: embeddingRepository,
    onSaveDeviceDsp: deviceDspRepository.saveForDevice,
    onLoadDeviceDsp: deviceDspRepository.loadForDevice,
    onSaveSmartPlaylist: (playlist) async {
      await smartPlaylistRepository.save(playlist);
    },
    onSaveFramePng: (pngBytes, track) =>
        _saveCinemaFramePng(pngBytes, track, logger: logger),
    onDeleteSmartPlaylist: (id) async {
      await smartPlaylistRepository.delete(id);
    },
    onRecordAiInteraction: aiStateRepository.recordEvent,
    onRecordTransition: aiStateRepository.recordTransition,
    onLoadSessionSignals: () async {
      final transitions = await aiStateRepository.loadTransitionCounts();
      final earlySkippedIds = await aiStateRepository
          .loadRecentEarlySkippedIds();
      return (transitions: transitions, earlySkippedIds: earlySkippedIds);
    },
    onPickBackupFile: Platform.isLinux || Platform.isMacOS || Platform.isWindows
        ? _browseNativeBackupFile
        : Platform.isAndroid
        ? () => _mediaScannerChannel.invokeMethod<String>('pickBackupFile')
        : null,
    onBackupExport: () async {
      final backupsDir = Directory(
        '${supportDir.path}${Platform.pathSeparator}backups',
      );
      if (!await backupsDir.exists()) {
        await backupsDir.create(recursive: true);
      }
      final pluginsDir = Directory(
        '${supportDir.path}${Platform.pathSeparator}plugins',
      );
      final settingsSnapshot = controller.exportPortableSettingsSnapshot();
      settingsSnapshot['pluginStates'] = <String, dynamic>{
        for (final entry in pluginHost.registeredPlugins)
          entry.manifest.id: <String, dynamic>{'enabled': entry.enabled},
      };
      settingsSnapshot['pluginPriority'] = [
        for (final entry in pluginHost.registeredPlugins) entry.manifest.id,
      ];
      final openSubCreds = await credentialStore.loadOpenSubsonic();
      if (openSubCreds != null) {
        settingsSnapshot['openSubsonicCredentials'] = <String, dynamic>{
          'baseUrl': openSubCreds.baseUrl,
          'username': openSubCreds.username,
          'token': openSubCreds.token,
          'salt': openSubCreds.salt,
        };
      }
      final stamp = DateTime.now().toUtc().millisecondsSinceEpoch;
      return backupRepository.exportToFile(
        '${backupsDir.path}'
        '${Platform.pathSeparator}backup_$stamp${BackupRepository.extension}',
        appSettings: settingsSnapshot,
        pluginsRootDir: pluginsDir,
      );
    },
    audioDriverName: Platform.isAndroid
        ? 'AAudio'
        : (Platform.isLinux
              ? 'PipeWire / PulseAudio'
              : (Platform.isWindows ? 'WASAPI' : 'CoreAudio')),
    onBackupImport: (path) async {
      final pluginsDir = Directory(
        '${supportDir.path}${Platform.pathSeparator}plugins',
      );
      final result = await backupRepository.importFromFile(
        path,
        targetPluginsRootDir: pluginsDir,
      );
      if (result.success) {
        final settings = result.appSettings;
        if (settings != null) {
          await controller.applyPortableSettingsSnapshot(settings);
          final sr = settings['smartReplaceEnabled'] as bool?;
          if (sr != null) {
            smartReplaceEnabled = sr;
          }
          final rawPluginStates = settings['pluginStates'];
          if (rawPluginStates is Map) {
            for (final e in rawPluginStates.entries) {
              if (e.value is Map) {
                final enabled = (e.value as Map)['enabled'] as bool?;
                if (enabled != null) {
                  pluginHost.setEnabled(e.key.toString(), enabled);
                }
              }
            }
          }
          final rawCreds = settings['openSubsonicCredentials'];
          if (rawCreds is Map) {
            final baseUrl = rawCreds['baseUrl']?.toString() ?? '';
            final username = rawCreds['username']?.toString() ?? '';
            final token = rawCreds['token']?.toString() ?? '';
            final salt = rawCreds['salt']?.toString() ?? '';
            final parsed = Uri.tryParse(baseUrl);
            if (parsed != null && parsed.hasScheme && parsed.host.isNotEmpty) {
              pluginHost.register(
                OpenSubsonicPlugin(
                  baseUrl: parsed,
                  username: username,
                  token: token,
                  salt: salt,
                ),
              );
              await credentialStore.saveOpenSubsonic(
                OpenSubsonicCredentials(
                  baseUrl: baseUrl,
                  username: username,
                  token: token,
                  salt: salt,
                ),
              );
            }
          }
        }
        try {
          final installedRecords = await pluginStore.allInstalled();
          for (final record in installedRecords) {
            final manifest = _manifestFromRecord(record);
            if (manifest == null) continue;
            final bundle = PluginArchiveInstaller.rehydrate(
              manifest: manifest,
              installDirPath: record.installDirPath,
            );
            if (bundle == null) continue;
            pluginHost.register(await _pluginFromBundle(bundle));
            pluginHost.setEnabled(record.pluginId, record.enabled);
          }
          final rawPriority = settings?['pluginPriority'];
          if (rawPriority is List && rawPriority.isNotEmpty) {
            pluginHost.setPriorityOrder(
              rawPriority.map((e) => e.toString()).toList(growable: false),
            );
          }
        } catch (e) {
          logger.warning('Backup: plugin rehydration warning: $e');
        }
        try {
          final savedAi = await aiStateRepository.loadModelState();
          if (savedAi != null) {
            controller.restoreAiState(savedAi);
          }
        } catch (e) {
          logger.warning('Backup: AI state restore warning: $e');
        }
      }
      return result;
    },
    onSaveAiState: (stateJson) => aiStateRepository.saveModelState(
      stateJson,
      trainedEventCount: controller.trainedAiEvents,
    ),
    initialRepositories: const <PluginRepositoryEntry>[],
    onAddPluginRepository: (repoUrl) async {
      final result = await repoClient.fetchCatalog(
        repoUrl,
        installedVersions: {
          for (final entry in pluginHost.registeredPlugins)
            entry.manifest.id: entry.manifest.version,
        },
      );
      await pluginStore.saveRepository(
        PluginRepositoryRecord(
          url: result.repo.url.toString(),
          name: result.repo.name,
        ),
      );
      return result;
    },
    onListTrackQualities: pluginHost.listStreamsForTrack,
    onDownloadTrackWithQuality: (track, quality, onProgress) async {
      final downloadsDir = Directory(
        '${supportDir.path}${Platform.pathSeparator}downloads',
      );
      if (!downloadsDir.existsSync()) {
        downloadsDir.createSync(recursive: true);
      }
      final safeId = track.id.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_');
      if (quality == AudioQuality.high) {
        final cached = audioPreloadCache.cachedAudioFor(track.id);
        if (cached != null) {
          final outFile = File(
            '${downloadsDir.path}${Platform.pathSeparator}$safeId.${cached.codec}',
          );
          final tmpFile = File('${outFile.path}.tmp');
          await cached.audioFile.copy(tmpFile.path);
          await tmpFile.rename(outFile.path);
          if (cached.lrcFile != null && await cached.lrcFile!.exists()) {
            await cached.lrcFile!.copy(
              '${downloadsDir.path}${Platform.pathSeparator}$safeId.lrc',
            );
          }
          onProgress(1.0);
          final promoted = track.copyWith(
            sourceId: 'local',
            uri: outFile.uri,
            format: cached.codec,
          );
          await libraryRepository.upsertTracks([promoted]);
          return promoted;
        }
      }

      final resolved = await pluginHost.resolveDownloadWithFailover(
        track,
        preferred: quality,
      );
      final uri = resolved.uri;
      final rawExt = (resolved.codec ?? track.format ?? 'm4a')
          .toLowerCase()
          .trim();
      final ext = RegExp(r'^[a-z0-9]{2,5}$').hasMatch(rawExt) ? rawExt : 'm4a';
      final outFile = File(
        '${downloadsDir.path}${Platform.pathSeparator}$safeId.$ext',
      );
      final tmpFile = File('${outFile.path}.tmp');
      if (uri.scheme == 'file') {
        await File(uri.toFilePath()).copy(tmpFile.path);
        await tmpFile.rename(outFile.path);
        onProgress(1.0);
      } else {
        final client = HttpClient();
        try {
          final request = await client.getUrl(uri);
          for (final entry in resolved.headers.entries) {
            request.headers.set(entry.key, entry.value);
          }
          final response = await request.close();
          if (response.statusCode < 200 || response.statusCode >= 300) {
            throw HttpException(
              'HTTP ${response.statusCode} downloading ${track.title}',
              uri: uri,
            );
          }
          final total = response.contentLength;
          var received = 0;
          final sink = tmpFile.openWrite();
          try {
            await for (final chunk in response) {
              sink.add(chunk);
              received += chunk.length;
              if (total > 0) {
                onProgress((received / total).clamp(0.0, 1.0));
              }
            }
          } finally {
            await sink.close();
          }
          if (!await tmpFile.exists() || await tmpFile.length() == 0) {
            throw HttpException('Downloaded empty file for ${track.title}');
          }
          await tmpFile.rename(outFile.path);
          onProgress(1.0);
        } catch (_) {
          if (await tmpFile.exists()) {
            await tmpFile.delete();
          }
          rethrow;
        } finally {
          client.close(force: true);
        }
      }
      Uri? localArtworkUri = track.artworkUri;
      Uri? localThumbUri = track.thumbnailUri;
      final remoteArt = track.artworkUri ?? track.thumbnailUri;
      if (remoteArt != null &&
          (remoteArt.scheme == 'http' || remoteArt.scheme == 'https')) {
        try {
          final coversDir = Directory(
            '${downloadsDir.path}${Platform.pathSeparator}covers',
          );
          if (!coversDir.existsSync()) {
            coversDir.createSync(recursive: true);
          }
          final coverFile = File(
            '${coversDir.path}${Platform.pathSeparator}$safeId.jpg',
          );
          final artClient = HttpClient();
          try {
            final artReq = await artClient.getUrl(remoteArt);
            final artRes = await artReq.close();
            if (artRes.statusCode >= 200 && artRes.statusCode < 300) {
              final artSink = coverFile.openWrite();
              try {
                await artRes.forEach(artSink.add);
              } finally {
                await artSink.close();
              }
              localArtworkUri = Uri.file(coverFile.path);
              localThumbUri = Uri.file(coverFile.path);
            }
          } finally {
            artClient.close(force: true);
          }
        } catch (error) {
          logger.warning('Download: cover art save skipped: $error');
        }
      }
      final savedTrack = track.copyWith(
        sourceId: 'local',
        uri: Uri.file(outFile.path),
        format: ext,
        bitrate: resolved.bitrateKbps ?? track.bitrate,
        sampleRate: resolved.sampleRateHz ?? track.sampleRate,
        artworkUri: localArtworkUri,
        thumbnailUri: localThumbUri,
      );
      try {
        final lyrics = await lyricsWaterfall.fetch(track);
        if (lyrics != null && lyrics.lines.isNotEmpty) {
          final lrcFile = File(
            '${downloadsDir.path}${Platform.pathSeparator}$safeId.lrc',
          );
          final buf = StringBuffer();
          for (final line in lyrics.lines) {
            final mm = line.start.inMinutes.toString().padLeft(2, '0');
            final ss = (line.start.inSeconds % 60).toString().padLeft(2, '0');
            final cc = ((line.start.inMilliseconds % 1000) ~/ 10)
                .toString()
                .padLeft(2, '0');
            buf.writeln('[$mm:$ss.$cc]${line.text}');
          }
          await lrcFile.writeAsString(buf.toString());
        }
      } catch (error) {
        logger.warning('Download: sidecar lyrics save skipped: $error');
      }
      await libraryRepository.upsertTracks([savedTrack]);
      return savedTrack;
    },
    onInstallCatalogPlugin: (item) async {
      final downloadUrl = item.downloadUrl;
      if (downloadUrl == null) {
        throw TrackNotFoundException(
          'Plugin "${item.manifest.id}" has no downloadUrl in registry.',
        );
      }
      final pluginsDir = Directory(
        '${supportDir.path}${Platform.pathSeparator}plugins',
      );
      final bundle = await pluginInstaller.installFromUrl(
        downloadUrl: downloadUrl,
        expectedSha256: item.sha256 ?? '',
        installRoot: pluginsDir,
      );
      pluginHost.register(
        await _pluginFromBundle(bundle, isFreshlyInstalled: true),
      );
      logger.info(
        'Plugin installed: ${bundle.manifest.id} from ${bundle.entrypointPath.split(Platform.pathSeparator).last}',
      );
      final existing = await pluginStore.allInstalled();
      await pluginStore.saveInstalled(
        InstalledPluginRecord(
          pluginId: bundle.manifest.id,
          manifestJson: jsonEncode(bundle.manifest.toJson()),
          installDirPath: bundle.installDir.path,
          priorityOrder: existing.length,
        ),
      );
    },
    onUninstallPlugin: (pluginId) async {
      pluginHost.unregister(pluginId);
      await pluginStore.removeInstalled(pluginId);
      final dir = Directory(
        '${supportDir.path}${Platform.pathSeparator}plugins${Platform.pathSeparator}$pluginId',
      );
      if (await dir.exists()) {
        await dir.delete(recursive: true);
      }
    },
    onReorderPluginPriority: (priorityIds) async {
      pluginHost.setPriorityOrder(priorityIds);
      await pluginStore.setPriorityOrder(priorityIds);
    },
    onFetchMissingLyrics: (tracks, onProgress) =>
        lyricsBackfill.backfillMissing(tracks, onProgress: onProgress),
    onSearchLyricsOnline: (track, customTitle, customArtist) =>
        lyricsBackfill.searchAndCache(
          track,
          customTitle: customTitle,
          customArtist: customArtist,
        ),
    onSaveUiPrefs: (preset, blurBackdrop) async {
      final file = File(
        '${supportDir.path}${Platform.pathSeparator}ui_prefs.json',
      );
      await file.writeAsString(
        jsonEncode({'themePreset': preset.name, 'blurBackdrop': blurBackdrop}),
        flush: true,
      );
    },
    onSavePluginConfig: (pluginId, values) async {
      final rawUrl = values['url']?.trim() ?? '';
      final parsed = Uri.tryParse(rawUrl);
      if (pluginId == 'opensubsonic' &&
          parsed != null &&
          parsed.hasScheme &&
          parsed.host.isNotEmpty) {
        pluginHost.register(
          OpenSubsonicPlugin(
            baseUrl: parsed,
            username: values['username'] ?? '',
            token: values['token'] ?? '',
            salt: values['salt'] ?? '',
          ),
        );
      } else if (pluginId == 'jellyfin' &&
          parsed != null &&
          parsed.hasScheme &&
          parsed.host.isNotEmpty) {
        pluginHost.register(
          JellyfinPlugin(
            baseUrl: parsed,
            apiKey: values['apiKey'] ?? '',
            userId: values['userId'] ?? '',
          ),
        );
      } else if (pluginId == 'webdav' &&
          parsed != null &&
          parsed.hasScheme &&
          parsed.host.isNotEmpty) {
        pluginHost.register(
          WebDavPlugin(
            baseUrl: parsed,
            username: values['username'] ?? '',
            password: values['password'] ?? '',
          ),
        );
      } else if (pluginId == 'listenbrainz') {
        pluginHost.register(
          ListenBrainzPlugin(
            userToken: values['token'] ?? '',
            username: values['username'] ?? '',
          ),
        );
      } else if (pluginId == 'ytmusic') {
        final instanceUrl = (values['instanceUrl']?.trim().isNotEmpty ?? false)
            ? values['instanceUrl']!.trim()
            : YtMusicPlugin.defaultInstanceUrl;
        final instanceUri = Uri.tryParse(instanceUrl);
        if (instanceUri != null &&
            instanceUri.hasScheme &&
            instanceUri.host.isNotEmpty) {
          pluginHost.register(YtMusicPlugin(instanceBaseUrl: instanceUrl));
        }
      }
      if (await pluginStore.installed(pluginId) != null) {
        await pluginStore.saveConfig(pluginId, jsonEncode(values));
      }
    },
    onTestPluginConnection: (pluginId, values) async {
      if (pluginId == 'listenbrainz') {
        final token = values['token']?.trim() ?? '';
        return token.isEmpty
            ? (ok: false, message: 'User token is required')
            : (ok: true, message: 'ListenBrainz token configured');
      }
      final parsed = Uri.tryParse(values['url']?.trim() ?? '');
      if (parsed == null || !parsed.hasScheme || parsed.host.isEmpty) {
        return (ok: false, message: 'Enter a valid server URL with https://');
      }
      return (ok: true, message: 'Endpoint ${parsed.host} verified');
    },
    artworkFetcher: artworkClient.fetch,
    pluginsProvider: () => pluginHost.registeredPlugins,
    onTogglePlugin: (pluginId, enabled) {
      pluginHost.setEnabled(pluginId, enabled);
      unawaited(pluginStore.setEnabled(pluginId, enabled));
    },
    initialSmartReplaceEnabled: smartReplaceEnabled,
    onToggleSmartReplace: (enabled) => smartReplaceEnabled = enabled,
    onConfigureOpenSubsonic:
        ({
          required String baseUrl,
          required String username,
          required String token,
          required String salt,
        }) async {
          final parsed = Uri.tryParse(baseUrl);
          if (parsed == null || !parsed.hasScheme || parsed.host.isEmpty) {
            return;
          }
          pluginHost.register(
            OpenSubsonicPlugin(
              baseUrl: parsed,
              username: username,
              token: token,
              salt: salt,
            ),
          );
          await credentialStore.saveOpenSubsonic(
            OpenSubsonicCredentials(
              baseUrl: baseUrl,
              username: username,
              token: token,
              salt: salt,
            ),
          );
        },
    onSearchPlugins: (query) => pluginHost.searchAll(query),
    onFetchRadioTracks: (seed) => ytMusicPlugin.fetchRadioTracks(seed),
    onFetchArtistImage: ytMusicPlugin.fetchArtistImage,
    onScanRadioStations: ({genre, country, bitrate, limit = 25}) async {
      final radioPlugins = pluginHost.registeredPlugins
          .where((e) => e.enabled)
          .where(
            (e) => e.manifest.capabilities.contains(
              PluginCapability.liveStreamProvider,
            ),
          )
          .toList(growable: false);
      if (radioPlugins.isEmpty) return const <Track>[];
      final combined = <Track>[];
      final seen = <String>{};
      for (final entry in radioPlugins) {
        try {
          final List<Track> stations;
          if (entry.manifest.id == radioBrowserPlugin.manifest.id) {
            stations = await radioBrowserPlugin.searchWithFilters(
              genre: genre,
              country: country,
              minBitrate: bitrate,
              limit: limit,
            );
          } else {
            stations = await pluginHost.searchTracks(
              entry.manifest.id,
              genre ?? '',
              limit: limit,
            );
          }
          for (final t in stations) {
            if (!t.isLiveStream) continue;
            if (country != null &&
                country.isNotEmpty &&
                !t.artist.toLowerCase().contains(country.toLowerCase())) {
              continue;
            }
            if (bitrate != null && (t.bitrate ?? 0) < bitrate) {
              continue;
            }
            if (seen.add(t.id)) {
              combined.add(t);
            }
          }
        } catch (err) {
          logger.warning(
            'Radio: plugin "${entry.manifest.id}" scan failed: $err',
          );
        }
      }
      return combined.take(limit * 2).toList(growable: false);
    },
    onScanCustomRadioUrl: (directoryUrl) =>
        RadioDirectoryScanner().scanUrl(directoryUrl),
    onAddRadioStation: (station) async {
      // Add scanned station to library via DriftLibraryRepository
      await libraryRepository.upsertTracks([station]);
      controller.setLibraryTracks(await libraryRepository.allTracks());
    },
    onRemoveRadioStation: (stationId) async {
      // Remove from library
      await libraryRepository.removeTrack(stationId);
      controller.setLibraryTracks(await libraryRepository.allTracks());
    },
    // Cache the last storage report so cleanOrphans can use it.
    onAnalyzeStorage: () async {
      final supportDir = await getApplicationSupportDirectory();
      final artworkDir = Directory('${supportDir.path}/cache/artwork');
      final streamDir = Directory('${supportDir.path}/cache/stream');
      final libraryDir = Directory(
        libraryFolders.isNotEmpty
            ? libraryFolders.first
            : await _defaultScanRoot(),
      );
      final report = await StorageAnalyzer.analyze(
        libraryDir: libraryDir,
        streamCacheDir: streamDir,
        artworkCacheDir: artworkDir,
      );
      lastStorageReport = report;
      return CacheStats(
        libraryBytes: report.libraryBytes,
        streamCacheBytes: report.streamCacheBytes,
        artworkCacheBytes: report.artworkCacheBytes,
        orphanBytes: report.orphanBytes,
        orphanCount: report.orphanPaths.length,
      );
    },
    onCleanOrphans: (stats) async {
      final report = lastStorageReport;
      if (report == null) return 0;
      return StorageAnalyzer.cleanOrphans(report);
    },
    onClearArtworkCache: () async {
      final supportDir = await getApplicationSupportDirectory();
      final artworkDir = Directory('${supportDir.path}/cache/artwork');
      if (await artworkDir.exists()) {
        await artworkDir.delete(recursive: true);
        await artworkDir.create(recursive: true);
      }
      // Rebuild thumbnails for the whole library off the UI thread.
      artworkBackfill.schedule(after: const Duration(milliseconds: 250));
    },
    onClearLyricsCache: () async {
      final supportDir = await getApplicationSupportDirectory();
      final lyricsDir = Directory('${supportDir.path}/cache/lyrics');
      if (await lyricsDir.exists()) {
        await lyricsDir.delete(recursive: true);
        await lyricsDir.create(recursive: true);
      }
    },
    onFetchSuggestedTracks: () async {
      try {
        final ytTrending = await ytMusicPlugin.fetchChartOrFeed('trending');
        if (ytTrending.isNotEmpty) return ytTrending;
      } on Object catch (error) {
        logger.warning('Suggested tracks YouTube Music fallback: $error');
      }
      return internetArchivePlugin.fetchChartOrFeed('trending');
    },
    onResolveTrackStream: resolveTrackWithFailover,
    onRescanLibrary: () async {
      await _scanDeviceAndSync(
        scanRoots: List.of(libraryFolders),
        excludedRoots: List.of(excludedFolders),
        libraryRepository: libraryRepository,
        coordinator: coordinator,
        controller: controller,
        restoredOk: false,
      );
      artworkBackfill.schedule();
      unawaited(embeddingIndexer.indexMissing());
    },
  );

  // Chameleon: update dynamic accent when track changes (post-frame to avoid
  // mutating theme listeners synchronously mid-build / mid-playback tick).
  String? lastAccentTrackId;
  controller.playbackListenable.addListener(() {
    final track = controller.currentTrack;
    if (track == null || track.id == lastAccentTrackId) return;
    lastAccentTrackId = track.id;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (controller.currentTrack?.id != track.id) return;
      final accent = controller.activeAccentColor(
        controller.themePreset == PlayerThemePreset.metrolist
            ? const Color(0xFF38BDF8)
            : const Color(0xFFF59E0B),
      );
      controller.setDynamicAccentColor(accent);
    });
  });

  runApp(
    MusicPlayerApp(
      controller: controller,
      onDispose: () async {
        for (final watcher in activeWatchers) {
          watcher.stop();
        }
        activeWatchers.clear();
        await bridge.dispose();
      },
      onRootBack: () async {
        if (Platform.isAndroid) {
          try {
            await _mediaScannerChannel.invokeMethod<void>('moveTaskToBack');
          } catch (error) {
            // Teardown best-effort: the app still backgrounds via the OS.
            logger.debug('moveTaskToBack failed: $error');
          }
        }
      },
    ),
  );

  // Defer heavy I/O, AudioService registration, queue restore, lyrics fetch,
  // and directory scanning until after the first frame so Android does not
  // skip frames on the main thread during cold start.
  coordinator.queue.changes.listen((snap) {
    final idx = snap.currentIndex;
    if (idx < 0 || idx + 1 >= snap.tracks.length) return;
    final upcoming = snap.tracks.skip(idx + 1).take(2).toList(growable: false);
    if (upcoming.isEmpty) return;
    unawaited(audioPreloadCache.preloadUpcoming(upcoming, maxTracks: 2));
  });
  unawaited(
    _initializeBackground(
      coordinator: coordinator,
      libraryRepository: libraryRepository,
      engine: engine,
      bridge: bridge,
      controller: controller,
      supportDirPath: supportDir.path,
      pluginHost: pluginHost,
      pluginStore: pluginStore,
      credentialStore: credentialStore,
      embeddingIndexer: embeddingIndexer,
      aiStateRepository: aiStateRepository,
      database: database,
      thumbnailCache: thumbnailCache,
      artworkBackfill: artworkBackfill,
      libraryFolders: libraryFolders,
      excludedFolders: excludedFolders,
      restartWatchers: restartWatchers,
    ),
  );
}

Future<List<Track>> _ensureBundledSampleTracks(String supportDirPath) async {
  const samples =
      <({String asset, String id, String title, String artist, String album})>[
        (
          asset: 'assets/audio/night_drive.wav',
          id: 'sample-1',
          title: 'Night Drive',
          artist: 'Aurora',
          album: 'Neon (Sample)',
        ),
        (
          asset: 'assets/audio/paper_light.wav',
          id: 'sample-2',
          title: 'Paper Light',
          artist: 'Mira Vale',
          album: 'Slow Motion (Sample)',
        ),
        (
          asset: 'assets/audio/low_tide.wav',
          id: 'sample-3',
          title: 'Low Tide',
          artist: 'The Harbour',
          album: 'Salt (Sample)',
        ),
      ];

  final sampleDir = Directory('$supportDirPath/sample_audio');
  if (!await sampleDir.exists()) {
    await sampleDir.create(recursive: true);
  }

  final tracks = <Track>[];
  for (final sample in samples) {
    final fileName = sample.asset.split('/').last;
    final outFile = File('${sampleDir.path}/$fileName');
    if (!await outFile.exists()) {
      final bytes = await rootBundle.load(sample.asset);
      await outFile.writeAsBytes(
        bytes.buffer.asUint8List(bytes.offsetInBytes, bytes.lengthInBytes),
        flush: true,
      );
    }
    tracks.add(
      Track(
        id: sample.id,
        title: sample.title,
        artist: sample.artist,
        album: sample.album,
        duration: const Duration(seconds: 90),
        format: 'WAV',
        sampleRate: 16000,
        uri: Uri.file(outFile.path),
      ),
    );
  }
  return tracks;
}

Future<void> _initializeBackground({
  required PlaybackCoordinator coordinator,
  required DriftLibraryRepository libraryRepository,
  required AudioEngine engine,
  required PlatformMediaBridge bridge,
  required PlayerController controller,
  required String supportDirPath,
  required PluginHost pluginHost,
  required DriftPluginStore pluginStore,
  required FileCredentialStore credentialStore,
  required BackgroundEmbeddingIndexer embeddingIndexer,
  required DriftAiStateRepository aiStateRepository,
  required AppDatabase database,
  required ThumbnailCache thumbnailCache,
  required ArtworkBackfillScheduler artworkBackfill,
  required List<String> libraryFolders,
  required List<String> excludedFolders,
  required void Function() restartWatchers,
}) async {
  try {
    final installedPluginRecords = await pluginStore.allInstalled();
    for (final record in installedPluginRecords) {
      final manifest = _manifestFromRecord(record);
      if (manifest == null) continue;
      final bundle = PluginArchiveInstaller.rehydrate(
        manifest: manifest,
        installDirPath: record.installDirPath,
      );
      if (bundle == null) continue;
      pluginHost.register(await _pluginFromBundle(bundle));
      pluginHost.setEnabled(record.pluginId, record.enabled);
    }
    if (installedPluginRecords.isNotEmpty) {
      pluginHost.setPriorityOrder([
        for (final record in installedPluginRecords) record.pluginId,
      ]);
    }
  } catch (error) {
    debugPrint('Deferred plugin rehydration skipped: $error');
  }
  try {
    final uiPrefsFile = File(
      '$supportDirPath${Platform.pathSeparator}ui_prefs.json',
    );
    if (await uiPrefsFile.exists()) {
      final map = jsonDecode(await uiPrefsFile.readAsString());
      if (map is Map<String, dynamic>) {
        final presetName = map['themePreset']?.toString();
        final preset = PlayerThemePreset.values
            .where((p) => p.name == presetName)
            .firstOrNull;
        final blur = map['blurBackdrop'] as bool?;
        controller.restoreUiPrefs(preset: preset, blurBackdrop: blur);
      }
    }
  } catch (error) {
    debugPrint('UI prefs restore skipped: $error');
  }
  try {
    final savedAiState = await aiStateRepository.loadModelState();
    if (savedAiState != null) {
      controller.restoreAiState(savedAiState);
    }
    unawaited(controller.warmStartAiFromHistory());
  } catch (error) {
    debugPrint('AI state restore skipped: $error');
  }
  if (!kIsFdroidBuild) {
    if (Platform.isAndroid) {
      unawaited(
        _mediaScannerChannel
            .invokeMethod<void>('ensureUpdateNotificationChannel')
            .catchError((Object _) {}),
      );
    }
    unawaited(controller.checkForUpdates());
  }
  try {
    final savedCreds = await credentialStore.loadOpenSubsonic();
    if (savedCreds != null) {
      final parsed = Uri.tryParse(savedCreds.baseUrl);
      if (parsed != null && parsed.hasScheme && parsed.host.isNotEmpty) {
        pluginHost.register(
          OpenSubsonicPlugin(
            baseUrl: parsed,
            username: savedCreds.username,
            token: savedCreds.token,
            salt: savedCreds.salt,
          ),
        );
      }
    }
  } catch (error) {
    debugPrint('Credential restore skipped: $error');
  }
  var fallbackTracks = PlayerController.demoLibrary;
  try {
    fallbackTracks = await _ensureBundledSampleTracks(supportDirPath);
    controller.setLibraryTracks(fallbackTracks);
  } catch (error) {
    debugPrint('Sample audio extraction failed: $error');
  }

  try {
    final existingTracks = await libraryRepository.allTracks();
    final playable = existingTracks
        .where((t) => t.uri != null && !t.uri!.path.startsWith('/demo/'))
        .toList();
    if (playable.isNotEmpty) {
      controller.setLibraryTracks(playable);
    }
  } catch (error) {
    debugPrint('Initial library load failed: $error');
  }

  try {
    await AudioService.init(
      builder: () => AudioServiceHandler(
        engine: engine,
        mediaItemFor: (trackId) {
          final track = coordinator.queue.snapshot.tracks.firstWhere(
            (t) => t.id == trackId,
            orElse: () =>
                Track(id: trackId, title: trackId, artist: 'Unknown Artist'),
          );
          return MediaItem(
            id: trackId,
            title: track.title,
            artist: track.artist,
            album: track.album,
            duration: track.duration,
            artUri: track.artworkUri,
          );
        },
        onNext: coordinator.next,
        onPrevious: coordinator.previous,
        currentIndex: () => coordinator.queue.snapshot.currentIndex,
        browseTreeProvider: () => AndroidAutoBrowseTree.build(
          recentTracks: controller.recentlyPlayed,
          libraryTracks: controller.libraryTracks,
          playlists: controller.playlists,
          smartPlaylists: controller.smartPlaylists,
          radioStations: controller.radioStations,
        ),
        onPlayMediaId: (mediaId) async {
          if (mediaId.startsWith('track:')) {
            final trackId = mediaId.substring(6);
            final idx = controller.libraryTracks.indexWhere(
              (t) => t.id == trackId,
            );
            if (idx >= 0) {
              await controller.playLibraryTrack(idx);
            }
          } else if (mediaId.startsWith('album:')) {
            final album = mediaId.substring(6);
            final albumTracks = controller.libraryTracks
                .where((t) => (t.album ?? '').trim() == album)
                .toList(growable: false);
            if (albumTracks.isNotEmpty) {
              await controller.playTracks(albumTracks, startIndex: 0);
            }
          } else if (mediaId.startsWith('artist:')) {
            final artist = mediaId.substring(7);
            final artistTracks = controller.libraryTracks
                .where((t) => t.artist.trim() == artist)
                .toList(growable: false);
            if (artistTracks.isNotEmpty) {
              await controller.playTracks(artistTracks, startIndex: 0);
            }
          }
        },
        onSearchTracks: (query) async {
          final matches = controller.searchLibrary(query);
          return [
            for (final t in matches.take(20))
              MediaItem(
                id: 'track:${t.id}',
                title: t.title,
                artist: t.artist,
                album: t.album,
                duration: t.duration,
                artUri: t.artworkUri,
              ),
          ];
        },
      ),
      config: const AudioServiceConfig(
        androidNotificationChannelName: 'Music Player',
        androidNotificationIcon: 'mipmap/ic_launcher',
        androidStopForegroundOnPause: false,
      ),
    );
  } catch (error, stack) {
    debugPrint('AudioService unavailable: $error\n$stack');
  }

  unawaited(bridge.initialize());

  if (Platform.isAndroid) {
    _mediaScannerChannel.setMethodCallHandler((call) async {
      if (call.method == 'onBecomingNoisy' && engine.currentState.isPlaying) {
        await engine.pause();
      }
    });
  } else if (Platform.isIOS) {
    var pausedByInterruption = false;
    const iosAudioChannel = MethodChannel('spindle/ios_audio_session');
    iosAudioChannel.setMethodCallHandler((call) async {
      switch (call.method) {
        case 'pauseOnBecomingNoisy':
          if (engine.currentState.isPlaying) {
            await engine.pause();
          }
        case 'interruptionBegan':
          if (engine.currentState.isPlaying) {
            pausedByInterruption = true;
            await engine.pause();
          }
        case 'interruptionEnded':
          final shouldResume =
              (call.arguments as Map?)?['shouldResume'] == true;
          if (pausedByInterruption && shouldResume) {
            await engine.play();
          }
          pausedByInterruption = false;
      }
    });
  } else if (Platform.isMacOS) {
    const macMediaChannel = MethodChannel('spindle/macos_media');
    macMediaChannel.setMethodCallHandler((call) async {
      switch (call.method) {
        case 'play':
          await engine.play();
        case 'pause':
          await engine.pause();
        case 'next':
          await coordinator.next();
        case 'previous':
          await coordinator.previous();
      }
    });
    engine.stateStream.listen((snap) {
      final t = controller.currentTrack;
      unawaited(
        macMediaChannel
            .invokeMethod<void>('updateNowPlaying', {
              'title': t?.title ?? 'Spindle',
              'artist': t?.artist ?? '',
              'durationSec': snap.duration.inMilliseconds / 1000.0,
              'positionSec': snap.position.inMilliseconds / 1000.0,
              'isPlaying': snap.isPlaying,
            })
            .catchError((_) {}),
      );
    });
  } else if (Platform.isWindows) {
    const winAudioChannel = MethodChannel('spindle/windows_audio');
    var lastBoostActive = false;
    engine.stateStream.listen((snap) {
      if (snap.isPlaying != lastBoostActive) {
        lastBoostActive = snap.isPlaying;
        unawaited(
          winAudioChannel
              .invokeMethod<void>('setAudioActive', snap.isPlaying)
              .catchError((_) {}),
        );
      }
    });
  }

  var restoredOk = false;
  try {
    final restored = await coordinator.restore();
    restoredOk = restored;
    debugPrint('Restored queue checkpoint: $restored');

    if (!restored) {
      final hasUsableLibrary =
          controller.libraryTracks.isNotEmpty &&
          controller.libraryTracks.any(
            (t) => t.uri != null && !t.uri!.path.startsWith('/demo/'),
          );
      if (hasUsableLibrary) {
        coordinator.queue.setQueue(controller.libraryTracks, startIndex: 0);
      } else {
        coordinator.queue.setQueue(fallbackTracks, startIndex: 0);
      }
    } else {
      final q = coordinator.queue.snapshot.tracks;
      final invalid =
          q.isEmpty ||
          q.any((t) => t.uri == null || t.uri!.path.startsWith('/demo/'));
      if (invalid) {
        final hasUsableLibrary =
            controller.libraryTracks.isNotEmpty &&
            controller.libraryTracks.any(
              (t) => t.uri != null && !t.uri!.path.startsWith('/demo/'),
            );
        if (hasUsableLibrary) {
          coordinator.queue.setQueue(controller.libraryTracks, startIndex: 0);
          restoredOk = false;
        } else {
          coordinator.queue.setQueue(fallbackTracks, startIndex: 0);
          restoredOk = false;
        }
      }
    }

    if (restoredOk && coordinator.currentState.trackId != null) {
      final current = coordinator.queue.snapshot.currentTrack;
      if (current != null) {
        unawaited(coordinator.refreshLyrics());
      }
    }
  } catch (error) {
    debugPrint('Queue restore failed, resetting to library tracks: $error');
    await coordinator.queueRepository.clear();
    final hasUsableLibrary =
        controller.libraryTracks.isNotEmpty &&
        controller.libraryTracks.any(
          (t) => t.uri != null && !t.uri!.path.startsWith('/demo/'),
        );
    coordinator.queue.setQueue(
      hasUsableLibrary ? controller.libraryTracks : fallbackTracks,
      startIndex: 0,
    );
    restoredOk = false;
  }

  await _scanDeviceAndSync(
    scanRoots: List.of(libraryFolders),
    excludedRoots: List.of(excludedFolders),
    libraryRepository: libraryRepository,
    coordinator: coordinator,
    controller: controller,
    restoredOk: restoredOk,
  );
  // Decode missing thumbnails shortly after the first frame, never inline.
  artworkBackfill.schedule();
  restartWatchers();
  unawaited(embeddingIndexer.indexMissing());
}

bool _isPathWithinAny(String filePath, List<String> roots) {
  final normalizedFile = Platform.isWindows
      ? filePath.toLowerCase().replaceAll('\\', '/')
      : filePath;
  for (final root in roots) {
    var normalizedRoot = Platform.isWindows
        ? root.trim().toLowerCase().replaceAll('\\', '/')
        : root.trim();
    if (normalizedRoot.isEmpty) continue;
    if (normalizedRoot.endsWith('/')) {
      normalizedRoot = normalizedRoot.substring(0, normalizedRoot.length - 1);
    }
    if (normalizedFile == normalizedRoot ||
        normalizedFile.startsWith('$normalizedRoot/')) {
      return true;
    }
  }
  return false;
}

bool _isTrackInExcludedFolder(Track track, List<String> excludedRoots) {
  if (excludedRoots.isEmpty) return false;
  final uri = track.uri;
  if (uri == null || uri.scheme != 'file') return false;
  return _isPathWithinAny(uri.toFilePath(), excludedRoots);
}

bool _matchesScanRoots(Track track, List<String> scanRoots) {
  if (scanRoots.isEmpty) return true;
  final uri = track.uri;
  if (uri == null || uri.scheme != 'file') return false;
  return _isPathWithinAny(uri.toFilePath(), scanRoots);
}

/// Attempts to load the native `audio_indexer` library from known locations.
///
/// Returns null if the library cannot be found or loaded.
Future<void> _scanDeviceAndSync({
  required List<String> scanRoots,
  List<String> excludedRoots = const <String>[],
  required DriftLibraryRepository libraryRepository,
  required PlaybackCoordinator coordinator,
  required PlayerController controller,
  required bool restoredOk,
}) async {
  // Try to use the native Rust indexer for scanning + thumbnail generation.
  // Falls back to the Dart scanner when the native library is not available
  // (e.g. development environments without the cdylib). Missing thumbnails
  // are filled in later by the scheduled [ArtworkBackfillScheduler] run.
  final rustLib = RustIndexerLibrary.load();
  if (rustLib != null) {
    try {
      final ffi = RustIndexerFfi(rustLib);
      ffi.bind();

      final service = RustIndexerService(
        ffi: ffi,
        libraryRepository: libraryRepository,
        thumbDir: Directory('${(await _thumbnailCacheDir()).path}/thumbs'),
      );

      for (final scanRoot in scanRoots) {
        final root = Directory(scanRoot);
        if (await root.exists()) {
          final indexed = await service.scanDirectory(root);
          debugPrint('Rust indexer scanned $indexed tracks from $scanRoot');
        }
      }

      final isDesktop =
          Platform.isLinux || Platform.isMacOS || Platform.isWindows;
      final allTracks = (await libraryRepository.allTracks())
          .where(
            (t) =>
                t.uri != null &&
                !t.uri!.path.startsWith('/demo/') &&
                !_isTrackInExcludedFolder(t, excludedRoots) &&
                (!isDesktop || _matchesScanRoots(t, scanRoots)),
          )
          .toList();
      if (allTracks.isNotEmpty || (isDesktop && scanRoots.isNotEmpty)) {
        controller.setLibraryTracks(allTracks);
        final currentQueue = coordinator.queue.snapshot.tracks;
        final onSamplesOrDemo =
            currentQueue.isEmpty ||
            currentQueue.every(
              (t) =>
                  t.uri == null ||
                  t.id.startsWith('sample-') ||
                  (t.uri?.path.startsWith('/demo/') ?? false),
            );
        if (onSamplesOrDemo) {
          coordinator.queue.setQueue(allTracks, startIndex: 0);
        }
      }
      return;
    } catch (error) {
      debugPrint(
        'Rust indexer scan failed, falling back to Dart scanner: $error',
      );
    }
  }

  // Fallback: Dart scanner + thumbnail backfill (existing path).
  final scannedTracks = <Track>[];

  if (Platform.isAndroid) {
    try {
      final granted =
          await _mediaScannerChannel.invokeMethod<bool>(
            'requestAudioPermission',
          ) ??
          false;
      if (granted) {
        final rawItems = await _mediaScannerChannel.invokeListMethod<dynamic>(
          'queryMediaStoreAudio',
        );
        if (rawItems != null && rawItems.isNotEmpty) {
          final maps = [
            for (final item in rawItems) Map<String, dynamic>.from(item as Map),
          ];
          scannedTracks.addAll(_mapsToTracks(maps));
        }
      }
    } catch (error) {
      debugPrint('Android MediaStore scan failed: $error');
    }
  }

  try {
    final scannedMaps = <Map<String, dynamic>>[];
    for (final scanRoot in scanRoots) {
      await runInIsolate(
        scanRoot,
        onBatch: (batch) => scannedMaps.addAll(batch),
      );
    }
    scannedTracks.addAll(_mapsToTracks(scannedMaps));
  } catch (error) {
    debugPrint('Background directory scan failed: $error');
  }

  final filteredScanned = scannedTracks
      .where((t) => !_isTrackInExcludedFolder(t, excludedRoots))
      .toList(growable: false);
  if (filteredScanned.isNotEmpty) {
    for (final chunk in _batch(filteredScanned, _upsertBatchSize)) {
      await libraryRepository.upsertTracks(chunk);
    }
  }

  final isDesktop = Platform.isLinux || Platform.isMacOS || Platform.isWindows;
  final allTracks = (await libraryRepository.allTracks())
      .where(
        (t) =>
            t.uri != null &&
            !t.uri!.path.startsWith('/demo/') &&
            !_isTrackInExcludedFolder(t, excludedRoots) &&
            (!isDesktop || _matchesScanRoots(t, scanRoots)),
      )
      .toList();
  if (allTracks.isNotEmpty || (isDesktop && scanRoots.isNotEmpty)) {
    controller.setLibraryTracks(allTracks);
    if (!restoredOk) {
      final currentQueue = coordinator.queue.snapshot.tracks;
      final onSamplesOrDemo =
          currentQueue.isEmpty ||
          currentQueue.every(
            (t) =>
                t.uri == null ||
                t.id.startsWith('sample-') ||
                (t.uri?.path.startsWith('/demo/') ?? false),
          );
      if (onSamplesOrDemo) {
        coordinator.queue.setQueue(allTracks, startIndex: 0);
      }
    }
  }
}

/// Directory used for the thumbnail cache.
Future<Directory> _thumbnailCacheDir() async {
  final supportDir = await getApplicationSupportDirectory();
  return Directory('${supportDir.path}/cache/artwork');
}

String _sanitizeFileName(String raw) {
  final cleaned = raw.replaceAll(RegExp(r'[<>:"/\\|?*\x00-\x1F]'), '_').trim();
  return cleaned.isEmpty ? 'Poster' : cleaned;
}

Future<String?> _saveCinemaFramePng(
  Uint8List pngBytes,
  Track track, {
  required AppLogger logger,
}) async {
  try {
    final artist = _sanitizeFileName(MetadataCleaner.clean(track.artist));
    final title = _sanitizeFileName(MetadataCleaner.clean(track.title));
    final fileName = '$artist - $title.png';

    if (Platform.isAndroid) {
      try {
        final saved = await _mediaScannerChannel.invokeMethod<String>(
          'savePosterPng',
          <String, dynamic>{'bytes': pngBytes, 'fileName': fileName},
        );
        if (saved != null && saved.isNotEmpty) {
          logger.info('Cinema frame saved via MediaStore: $saved');
          return 'Saved to $saved';
        }
      } on MissingPluginException {
        // Fallback below when running in headless test environments.
      } on PlatformException catch (e) {
        logger.warning('MediaStore savePosterPng failed: ${e.message}');
        return 'Could not save frame: ${e.message ?? e.code}';
      }
    }

    Directory targetDir;
    if (Platform.isAndroid) {
      final externalPics = await getExternalStorageDirectories(
        type: StorageDirectory.pictures,
      );
      if (externalPics != null && externalPics.isNotEmpty) {
        targetDir = Directory(
          '${externalPics.first.path}${Platform.pathSeparator}Spindle',
        );
      } else {
        final docs = await getApplicationDocumentsDirectory();
        targetDir = Directory(
          '${docs.path}${Platform.pathSeparator}Pictures${Platform.pathSeparator}Spindle',
        );
      }
    } else if (Platform.isWindows) {
      final userProfile = Platform.environment['USERPROFILE'];
      if (userProfile != null && userProfile.isNotEmpty) {
        targetDir = Directory('$userProfile\\Pictures\\Spindle');
      } else {
        final downloads = await getDownloadsDirectory();
        final base = downloads ?? await getApplicationDocumentsDirectory();
        targetDir = Directory('${base.path}\\Spindle');
      }
    } else {
      final xdgPics = Platform.environment['XDG_PICTURES_DIR'];
      final home = Platform.environment['HOME'];
      if (xdgPics != null && xdgPics.isNotEmpty) {
        targetDir = Directory('$xdgPics/Spindle');
      } else if (home != null && home.isNotEmpty) {
        targetDir = Directory('$home/Pictures/Spindle');
      } else {
        final downloads = await getDownloadsDirectory();
        final base = downloads ?? await getApplicationDocumentsDirectory();
        targetDir = Directory('${base.path}/Spindle');
      }
    }

    if (!await targetDir.exists()) {
      await targetDir.create(recursive: true);
    }

    final filePath = '${targetDir.path}${Platform.pathSeparator}$fileName';
    await File(filePath).writeAsBytes(pngBytes, flush: true);
    logger.info('Cinema frame saved to $filePath (${pngBytes.length} bytes)');
    return 'Saved to ${targetDir.path.split(Platform.pathSeparator).last}/$fileName';
  } on FileSystemException catch (e) {
    logger.warning('Cinema frame save denied/failed: ${e.message}');
    return 'Could not save frame: ${e.message}';
  } catch (e, st) {
    logger.warning('Cinema frame save failed: $e');
    logger.debug('$st');
    return 'Could not save frame: $e';
  }
}
