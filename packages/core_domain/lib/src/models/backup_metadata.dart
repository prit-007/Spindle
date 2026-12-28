/// Metadata describing a backup archive.
///
/// Kept pure-Dart (no Flutter, no `dart:io`) so it can be unit-tested in
/// `core_domain` without platform dependencies.
final class BackupMetadata {
  /// Creates backup metadata.
  const BackupMetadata({
    required this.version,
    required this.createdAt,
    required this.schemaVersion,
    required this.trackCount,
    required this.playlistCount,
    required this.playCount,
    required this.includesArtwork,
    required this.includesLyrics,
    required this.includesWaveforms,
    required this.deviceCount,
    this.pluginCount = 0,
    this.includesSettings = false,
    this.checksum,
  });

  /// Backup format version (increment when the archive format changes).
  final int version;

  /// When the backup was created (UTC).
  final DateTime createdAt;

  /// Database schema version at backup time.
  final int schemaVersion;

  /// Number of tracks in the backup.
  final int trackCount;

  /// Number of playlists in the backup.
  final int playlistCount;

  /// Total number of play events in the backup.
  final int playCount;

  /// Whether artwork URIs are included.
  final bool includesArtwork;

  /// Whether lyrics are included.
  final bool includesLyrics;

  /// Whether waveform peaks are included.
  final bool includesWaveforms;

  /// Number of device DSP profiles in the backup.
  final int deviceCount;

  /// Number of installed plugins in the backup.
  final int pluginCount;

  /// Whether portable app settings & presets are included.
  final bool includesSettings;

  /// Optional SHA-256 checksum over the serialized tables payload.
  final String? checksum;

  /// Creates a copy with the given fields replaced.
  BackupMetadata copyWith({
    int? version,
    DateTime? createdAt,
    int? schemaVersion,
    int? trackCount,
    int? playlistCount,
    int? playCount,
    bool? includesArtwork,
    bool? includesLyrics,
    bool? includesWaveforms,
    int? deviceCount,
    int? pluginCount,
    bool? includesSettings,
    String? checksum,
  }) => BackupMetadata(
    version: version ?? this.version,
    createdAt: createdAt ?? this.createdAt,
    schemaVersion: schemaVersion ?? this.schemaVersion,
    trackCount: trackCount ?? this.trackCount,
    playlistCount: playlistCount ?? this.playlistCount,
    playCount: playCount ?? this.playCount,
    includesArtwork: includesArtwork ?? this.includesArtwork,
    includesLyrics: includesLyrics ?? this.includesLyrics,
    includesWaveforms: includesWaveforms ?? this.includesWaveforms,
    deviceCount: deviceCount ?? this.deviceCount,
    pluginCount: pluginCount ?? this.pluginCount,
    includesSettings: includesSettings ?? this.includesSettings,
    checksum: checksum ?? this.checksum,
  );

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is BackupMetadata &&
          runtimeType == other.runtimeType &&
          version == other.version &&
          createdAt == other.createdAt &&
          schemaVersion == other.schemaVersion &&
          trackCount == other.trackCount &&
          playlistCount == other.playlistCount &&
          playCount == other.playCount &&
          includesArtwork == other.includesArtwork &&
          includesLyrics == other.includesLyrics &&
          includesWaveforms == other.includesWaveforms &&
          deviceCount == other.deviceCount &&
          pluginCount == other.pluginCount &&
          includesSettings == other.includesSettings;

  @override
  int get hashCode => Object.hash(
    version,
    createdAt,
    schemaVersion,
    trackCount,
    playlistCount,
    playCount,
    includesArtwork,
    includesLyrics,
    includesWaveforms,
    deviceCount,
    pluginCount,
    includesSettings,
  );

  @override
  String toString() =>
      'BackupMetadata(v$version, $schemaVersion schema, $trackCount tracks, $playlistCount playlists)';

  /// Serializes to JSON for storage in a backup archive.
  Map<String, dynamic> toJson() => {
    'version': version,
    'createdAt': createdAt.toUtc().millisecondsSinceEpoch,
    'schemaVersion': schemaVersion,
    'trackCount': trackCount,
    'playlistCount': playlistCount,
    'playCount': playCount,
    'includesArtwork': includesArtwork,
    'includesLyrics': includesLyrics,
    'includesWaveforms': includesWaveforms,
    'deviceCount': deviceCount,
    'pluginCount': pluginCount,
    'includesSettings': includesSettings,
    if (checksum != null) 'checksum': checksum,
  };

  /// Deserializes from JSON.
  factory BackupMetadata.fromJson(Map<String, dynamic> json) => BackupMetadata(
    version: json['version'] as int? ?? 1,
    createdAt: DateTime.fromMillisecondsSinceEpoch(
      (json['createdAt'] as num?)?.toInt() ?? 0,
    ).toUtc(),
    schemaVersion: json['schemaVersion'] as int? ?? 1,
    trackCount: json['trackCount'] as int? ?? 0,
    playlistCount: json['playlistCount'] as int? ?? 0,
    playCount: json['playCount'] as int? ?? 0,
    includesArtwork: json['includesArtwork'] as bool? ?? false,
    includesLyrics: json['includesLyrics'] as bool? ?? false,
    includesWaveforms: json['includesWaveforms'] as bool? ?? false,
    deviceCount: json['deviceCount'] as int? ?? 0,
    pluginCount: json['pluginCount'] as int? ?? 0,
    includesSettings: json['includesSettings'] as bool? ?? false,
    checksum: json['checksum'] as String?,
  );
}

/// Result of a backup operation.
final class BackupResult {
  /// Creates a backup result.
  const BackupResult({
    required this.success,
    this.metadata,
    this.filePath,
    this.error,
  });

  /// Whether the backup succeeded.
  final bool success;

  /// Metadata about the backup (only valid when [success] is true).
  final BackupMetadata? metadata;

  /// Path to the exported `.mplaybackup` file, when applicable.
  final String? filePath;

  /// Error message (only valid when [success] is false).
  final String? error;

  @override
  String toString() =>
      success ? 'Backup OK: $metadata' : 'Backup failed: $error';
}

/// Result of a restore operation.
final class RestoreResult {
  /// Creates a restore result.
  const RestoreResult({
    required this.success,
    this.metadata,
    this.appSettings,
    this.error,
  });

  /// Whether the restore succeeded.
  final bool success;

  /// Metadata from the restored backup (only valid when [success] is true).
  final BackupMetadata? metadata;

  /// Restored portable settings/presets snapshot, when present in the archive.
  final Map<String, dynamic>? appSettings;

  /// Error message (only valid when [success] is false).
  final String? error;

  @override
  String toString() =>
      success ? 'Restore OK: $metadata' : 'Restore failed: $error';
}

/// The current backup archive format version.
const int backupFormatVersion = 1;
