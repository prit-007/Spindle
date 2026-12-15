import 'package:drift/drift.dart';

import 'package:core_domain/core_domain.dart' show RepeatMode;

part 'database.g.dart';

@DataClassName('TrackRow')
class Tracks extends Table {
  TextColumn get id => text()();
  TextColumn get sourceId => text().withDefault(const Constant('local'))();
  TextColumn get uri => text().unique().nullable()();
  TextColumn get title => text()();
  TextColumn get artist =>
      text().withDefault(const Constant('Unknown Artist'))();
  TextColumn get album => text().nullable()();
  TextColumn get composer => text().nullable()();
  IntColumn get durationMs => integer().withDefault(const Constant(0))();
  IntColumn get mtimeMs => integer().nullable()();
  IntColumn get byteSize => integer().nullable()();
  TextColumn get audioHash => text().nullable()();
  BlobColumn get waveformPeaks => blob().nullable()();
  TextColumn get lyricsText => text().nullable()();
  TextColumn get artworkUri => text().nullable()();
  TextColumn get thumbnailUri => text().nullable()();
  IntColumn get dominantColor => integer().nullable()();
  IntColumn get secondaryColor => integer().nullable()();
  TextColumn get genre => text().nullable()();
  IntColumn get year => integer().nullable()();
  IntColumn get trackNumber => integer().nullable()();
  IntColumn get discNumber => integer().nullable()();
  IntColumn get bitrate => integer().nullable()();
  IntColumn get sampleRate => integer().nullable()();
  TextColumn get format => text().nullable()();
  TextColumn get sortKey => text().withDefault(const Constant('#'))();
  BoolColumn get isExplicit => boolean().withDefault(const Constant(false))();
  IntColumn get addedAtMs =>
      integer().clientDefault(() => DateTime.now().millisecondsSinceEpoch)();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

@DataClassName('QueueEntryRow')
class QueueEntries extends Table {
  IntColumn get positionIndex => integer()();
  TextColumn get trackId => text().customConstraint(
    'NOT NULL REFERENCES tracks (id) ON DELETE CASCADE',
  )();

  @override
  String get tableName => 'queue_entries';

  @override
  Set<Column<Object>> get primaryKey => {positionIndex};
}

@DataClassName('PlaybackSessionRow')
class PlaybackSessions extends Table {
  IntColumn get singletonId => integer().withDefault(const Constant(1))();
  IntColumn get activeIndex => integer().withDefault(const Constant(0))();
  IntColumn get positionMs => integer().withDefault(const Constant(0))();
  BoolColumn get shuffleEnabled =>
      boolean().withDefault(const Constant(false))();
  IntColumn get repeatMode => intEnum<RepeatMode>()();
  IntColumn get updatedAtMs => integer()();

  @override
  String get tableName => 'playback_session';

  @override
  Set<Column<Object>> get primaryKey => {singletonId};
}

@DataClassName('LyricsCacheRow')
class LyricsCache extends Table {
  TextColumn get trackSignature => text()();
  TextColumn get trackId => text()();
  TextColumn get sourceId => text()();
  TextColumn get payloadJson => text().nullable()();
  IntColumn get notFoundAtMs => integer().nullable()();
  IntColumn get updatedAtMs => integer()();

  @override
  String get tableName => 'lyrics_cache';

  @override
  Set<Column<Object>> get primaryKey => {trackSignature};
}

@DataClassName('ScrobbleRow')
class ScrobbleOutbox extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get trackId => text()();
  TextColumn get sourceId => text()();
  IntColumn get playedAtMs => integer()();
  IntColumn get durationMs => integer().withDefault(const Constant(0))();
  TextColumn get payloadJson => text().nullable()();

  @override
  String get tableName => 'scrobble_outbox';
}

@DataClassName('TrackEmbeddingRow')
class TrackEmbeddings extends Table {
  TextColumn get trackId => text()();
  BlobColumn get vectorBlob => blob()();
  TextColumn get modelVersion => text()();
  IntColumn get extractedAtMs => integer()();

  @override
  String get tableName => 'track_embeddings';

  @override
  Set<Column<Object>> get primaryKey => {trackId};
}

@DataClassName('PlaylistRow')
class Playlists extends Table {
  TextColumn get id => text()();
  TextColumn get name => text()();
  IntColumn get createdAtMs => integer().nullable()();
  IntColumn get updatedAtMs => integer().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

@DataClassName('PlaylistEntryRow')
class PlaylistEntries extends Table {
  TextColumn get playlistId => text().customConstraint(
    'NOT NULL REFERENCES playlists (id) ON DELETE CASCADE',
  )();
  TextColumn get trackId => text()();
  IntColumn get positionIndex => integer()();

  @override
  Set<Column<Object>> get primaryKey => {playlistId, positionIndex};
}

@DataClassName('InteractionEventRow')
class InteractionEvents extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get trackId => text()();
  TextColumn get eventType => text()();
  RealColumn get reward => real()();
  IntColumn get hourOfDay => integer()();
  IntColumn get dayOfWeek => integer()();
  TextColumn get moodContext => text().nullable()();
  IntColumn get createdAtMs => integer()();

  @override
  String get tableName => 'interaction_events';
}

@DataClassName('AiModelStateRow')
class AiModelState extends Table {
  IntColumn get singletonId => integer().withDefault(const Constant(1))();
  TextColumn get stateJson => text()();
  IntColumn get trainedEventCount => integer().withDefault(const Constant(0))();
  IntColumn get updatedAtMs => integer()();

  @override
  String get tableName => 'ai_model_state';

  @override
  Set<Column<Object>> get primaryKey => {singletonId};
}

@DataClassName('DeviceDspProfileRow')
class DeviceDspProfiles extends Table {
  TextColumn get deviceId => text()();
  TextColumn get profileJson => text()();
  IntColumn get updatedAtMs => integer()();

  @override
  String get tableName => 'device_dsp_profiles';

  @override
  Set<Column<Object>> get primaryKey => {deviceId};
}

@DataClassName('LayoutConfigRow')
class LayoutConfigs extends Table {
  TextColumn get screenId => text()();
  TextColumn get configJson => text()();
  IntColumn get updatedAtMs => integer()();

  @override
  String get tableName => 'layout_configs';

  @override
  Set<Column<Object>> get primaryKey => {screenId};
}

@DataClassName('InstalledPluginRow')
class InstalledPlugins extends Table {
  TextColumn get pluginId => text()();
  TextColumn get manifestJson => text()();
  TextColumn get installDirPath => text()();
  BoolColumn get enabled => boolean().withDefault(const Constant(true))();
  IntColumn get priorityOrder => integer().withDefault(const Constant(0))();
  TextColumn get configJson => text().withDefault(const Constant('{}'))();
  IntColumn get installedAtMs => integer()();

  @override
  String get tableName => 'installed_plugins';

  @override
  Set<Column<Object>> get primaryKey => {pluginId};
}

@DataClassName('PluginRepositoryRow')
class PluginRepositories extends Table {
  TextColumn get url => text()();
  TextColumn get name => text()();
  IntColumn get lastSyncedAtMs => integer().nullable()();

  @override
  String get tableName => 'plugin_repositories';

  @override
  Set<Column<Object>> get primaryKey => {url};
}

class SmartPlaylists extends Table {
  TextColumn get id => text()();
  TextColumn get name => text()();
  TextColumn get rulesJson => text()();
  IntColumn get updatedAtMs => integer()();

  @override
  String get tableName => 'smart_playlists';

  @override
  Set<Column<Object>> get primaryKey => {id};
}

@DriftDatabase(
  tables: [
    Tracks,
    QueueEntries,
    PlaybackSessions,
    LyricsCache,
    ScrobbleOutbox,
    TrackEmbeddings,
    Playlists,
    PlaylistEntries,
    InteractionEvents,
    AiModelState,
    DeviceDspProfiles,
    LayoutConfigs,
    InstalledPlugins,
    PluginRepositories,
    SmartPlaylists,
  ],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase(super.e);

  @override
  int get schemaVersion => 13;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (m) async {
      await m.createAll();
      await _createFts();
    },
    onUpgrade: (m, from, to) async {
      if (from < 2) {
        await m.addColumn(tracks, tracks.genre);
        await m.addColumn(tracks, tracks.year);
        await m.addColumn(tracks, tracks.trackNumber);
        await m.addColumn(tracks, tracks.discNumber);
        await m.addColumn(tracks, tracks.bitrate);
        await m.addColumn(tracks, tracks.sampleRate);
        await m.addColumn(tracks, tracks.format);
      }
      if (from < 3) {
        await m.addColumn(tracks, tracks.dominantColor);
      }
      if (from < 4) {
        await m.createTable(trackEmbeddings);
      }
      if (from < 5) {
        await m.addColumn(tracks, tracks.secondaryColor);
      }
      if (from < 6) {
        await m.createTable(playlists);
        await m.createTable(playlistEntries);
      }
      if (from < 7) {
        await m.createTable(interactionEvents);
        await m.createTable(aiModelState);
        await m.createTable(deviceDspProfiles);
      }
      if (from < 8) {
        await m.createTable(installedPlugins);
        await m.createTable(pluginRepositories);
      }
      if (from < 9) {
        await m.createTable(layoutConfigs);
      }
      if (from < 10) {
        await m.addColumn(tracks, tracks.thumbnailUri);
      }
      if (from < 11) {
        await m.addColumn(tracks, tracks.sortKey);
      }
      if (from < 12) {
        await _createTrigramFts();
      }
      if (from < 13) {
        await m.createTable(smartPlaylists);
      }
    },
    beforeOpen: (details) async {
      await customStatement('PRAGMA journal_mode = WAL');
      await customStatement('PRAGMA foreign_keys = ON');
    },
  );

  Future<void> _createFts() async {
    await customStatement('''
      CREATE VIRTUAL TABLE IF NOT EXISTS tracks_fts USING fts5(
        title,
        artist,
        album,
        composer,
        lyrics_text,
        content='tracks',
        content_rowid='rowid',
        tokenize='unicode61 remove_diacritics 2'
      )
    ''');

    await customStatement('''
      CREATE TRIGGER IF NOT EXISTS tracks_fts_ai AFTER INSERT ON tracks BEGIN
        INSERT INTO tracks_fts(rowid, title, artist, album, composer, lyrics_text)
        VALUES (
          new.rowid,
          new.title,
          new.artist,
          coalesce(new.album, ''),
          coalesce(new.composer, ''),
          coalesce(new.lyrics_text, '')
        );
      END
    ''');

    await customStatement('''
      CREATE TRIGGER IF NOT EXISTS tracks_fts_ad AFTER DELETE ON tracks BEGIN
        INSERT INTO tracks_fts(tracks_fts, rowid, title, artist, album, composer, lyrics_text)
        VALUES (
          'delete',
          old.rowid,
          old.title,
          old.artist,
          coalesce(old.album, ''),
          coalesce(old.composer, ''),
          coalesce(old.lyrics_text, '')
        );
      END
    ''');

    await customStatement('''
      CREATE TRIGGER IF NOT EXISTS tracks_fts_au AFTER UPDATE ON tracks BEGIN
        INSERT INTO tracks_fts(tracks_fts, rowid, title, artist, album, composer, lyrics_text)
        VALUES (
          'delete',
          old.rowid,
          old.title,
          old.artist,
          coalesce(old.album, ''),
          coalesce(old.composer, ''),
          coalesce(old.lyrics_text, '')
        );
        INSERT INTO tracks_fts(rowid, title, artist, album, composer, lyrics_text)
        VALUES (
          new.rowid,
          new.title,
          new.artist,
          coalesce(new.album, ''),
          coalesce(new.composer, ''),
          coalesce(new.lyrics_text, '')
        );
      END
    ''');

    await _createTrigramFts();
  }

  Future<void> _createTrigramFts() async {
    await customStatement('''
      CREATE VIRTUAL TABLE IF NOT EXISTS tracks_fts_trigram USING fts5(
        title,
        artist,
        album,
        content='tracks',
        content_rowid='rowid',
        tokenize='trigram'
      )
    ''');

    await customStatement('''
      CREATE TRIGGER IF NOT EXISTS tracks_fts_trigram_ai AFTER INSERT ON tracks BEGIN
        INSERT INTO tracks_fts_trigram(rowid, title, artist, album)
        VALUES (
          new.rowid,
          new.title,
          new.artist,
          coalesce(new.album, '')
        );
      END
    ''');

    await customStatement('''
      CREATE TRIGGER IF NOT EXISTS tracks_fts_trigram_ad AFTER DELETE ON tracks BEGIN
        INSERT INTO tracks_fts_trigram(tracks_fts_trigram, rowid, title, artist, album)
        VALUES (
          'delete',
          old.rowid,
          old.title,
          old.artist,
          coalesce(old.album, '')
        );
      END
    ''');

    await customStatement('''
      CREATE TRIGGER IF NOT EXISTS tracks_fts_trigram_au AFTER UPDATE ON tracks BEGIN
        INSERT INTO tracks_fts_trigram(tracks_fts_trigram, rowid, title, artist, album)
        VALUES (
          'delete',
          old.rowid,
          old.title,
          old.artist,
          coalesce(old.album, '')
        );
        INSERT INTO tracks_fts_trigram(rowid, title, artist, album)
        VALUES (
          new.rowid,
          new.title,
          new.artist,
          coalesce(new.album, '')
        );
      END
    ''');

    await customStatement(
      "INSERT INTO tracks_fts_trigram(tracks_fts_trigram) VALUES('rebuild')",
    );
  }
}
