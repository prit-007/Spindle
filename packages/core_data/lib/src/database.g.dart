// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'database.dart';

// ignore_for_file: type=lint
class $TracksTable extends Tracks with TableInfo<$TracksTable, TrackRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $TracksTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _sourceIdMeta = const VerificationMeta(
    'sourceId',
  );
  @override
  late final GeneratedColumn<String> sourceId = GeneratedColumn<String>(
    'source_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('local'),
  );
  static const VerificationMeta _uriMeta = const VerificationMeta('uri');
  @override
  late final GeneratedColumn<String> uri = GeneratedColumn<String>(
    'uri',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways('UNIQUE'),
  );
  static const VerificationMeta _titleMeta = const VerificationMeta('title');
  @override
  late final GeneratedColumn<String> title = GeneratedColumn<String>(
    'title',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _artistMeta = const VerificationMeta('artist');
  @override
  late final GeneratedColumn<String> artist = GeneratedColumn<String>(
    'artist',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('Unknown Artist'),
  );
  static const VerificationMeta _albumMeta = const VerificationMeta('album');
  @override
  late final GeneratedColumn<String> album = GeneratedColumn<String>(
    'album',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _composerMeta = const VerificationMeta(
    'composer',
  );
  @override
  late final GeneratedColumn<String> composer = GeneratedColumn<String>(
    'composer',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _durationMsMeta = const VerificationMeta(
    'durationMs',
  );
  @override
  late final GeneratedColumn<int> durationMs = GeneratedColumn<int>(
    'duration_ms',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _mtimeMsMeta = const VerificationMeta(
    'mtimeMs',
  );
  @override
  late final GeneratedColumn<int> mtimeMs = GeneratedColumn<int>(
    'mtime_ms',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _byteSizeMeta = const VerificationMeta(
    'byteSize',
  );
  @override
  late final GeneratedColumn<int> byteSize = GeneratedColumn<int>(
    'byte_size',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _audioHashMeta = const VerificationMeta(
    'audioHash',
  );
  @override
  late final GeneratedColumn<String> audioHash = GeneratedColumn<String>(
    'audio_hash',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _waveformPeaksMeta = const VerificationMeta(
    'waveformPeaks',
  );
  @override
  late final GeneratedColumn<Uint8List> waveformPeaks =
      GeneratedColumn<Uint8List>(
        'waveform_peaks',
        aliasedName,
        true,
        type: DriftSqlType.blob,
        requiredDuringInsert: false,
      );
  static const VerificationMeta _lyricsTextMeta = const VerificationMeta(
    'lyricsText',
  );
  @override
  late final GeneratedColumn<String> lyricsText = GeneratedColumn<String>(
    'lyrics_text',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _artworkUriMeta = const VerificationMeta(
    'artworkUri',
  );
  @override
  late final GeneratedColumn<String> artworkUri = GeneratedColumn<String>(
    'artwork_uri',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _thumbnailUriMeta = const VerificationMeta(
    'thumbnailUri',
  );
  @override
  late final GeneratedColumn<String> thumbnailUri = GeneratedColumn<String>(
    'thumbnail_uri',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _dominantColorMeta = const VerificationMeta(
    'dominantColor',
  );
  @override
  late final GeneratedColumn<int> dominantColor = GeneratedColumn<int>(
    'dominant_color',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _secondaryColorMeta = const VerificationMeta(
    'secondaryColor',
  );
  @override
  late final GeneratedColumn<int> secondaryColor = GeneratedColumn<int>(
    'secondary_color',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _genreMeta = const VerificationMeta('genre');
  @override
  late final GeneratedColumn<String> genre = GeneratedColumn<String>(
    'genre',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _yearMeta = const VerificationMeta('year');
  @override
  late final GeneratedColumn<int> year = GeneratedColumn<int>(
    'year',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _trackNumberMeta = const VerificationMeta(
    'trackNumber',
  );
  @override
  late final GeneratedColumn<int> trackNumber = GeneratedColumn<int>(
    'track_number',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _discNumberMeta = const VerificationMeta(
    'discNumber',
  );
  @override
  late final GeneratedColumn<int> discNumber = GeneratedColumn<int>(
    'disc_number',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _bitrateMeta = const VerificationMeta(
    'bitrate',
  );
  @override
  late final GeneratedColumn<int> bitrate = GeneratedColumn<int>(
    'bitrate',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _sampleRateMeta = const VerificationMeta(
    'sampleRate',
  );
  @override
  late final GeneratedColumn<int> sampleRate = GeneratedColumn<int>(
    'sample_rate',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _formatMeta = const VerificationMeta('format');
  @override
  late final GeneratedColumn<String> format = GeneratedColumn<String>(
    'format',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _sortKeyMeta = const VerificationMeta(
    'sortKey',
  );
  @override
  late final GeneratedColumn<String> sortKey = GeneratedColumn<String>(
    'sort_key',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('#'),
  );
  static const VerificationMeta _isExplicitMeta = const VerificationMeta(
    'isExplicit',
  );
  @override
  late final GeneratedColumn<bool> isExplicit = GeneratedColumn<bool>(
    'is_explicit',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("is_explicit" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _addedAtMsMeta = const VerificationMeta(
    'addedAtMs',
  );
  @override
  late final GeneratedColumn<int> addedAtMs = GeneratedColumn<int>(
    'added_at_ms',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    clientDefault: () => DateTime.now().millisecondsSinceEpoch,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    sourceId,
    uri,
    title,
    artist,
    album,
    composer,
    durationMs,
    mtimeMs,
    byteSize,
    audioHash,
    waveformPeaks,
    lyricsText,
    artworkUri,
    thumbnailUri,
    dominantColor,
    secondaryColor,
    genre,
    year,
    trackNumber,
    discNumber,
    bitrate,
    sampleRate,
    format,
    sortKey,
    isExplicit,
    addedAtMs,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'tracks';
  @override
  VerificationContext validateIntegrity(
    Insertable<TrackRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('source_id')) {
      context.handle(
        _sourceIdMeta,
        sourceId.isAcceptableOrUnknown(data['source_id']!, _sourceIdMeta),
      );
    }
    if (data.containsKey('uri')) {
      context.handle(
        _uriMeta,
        uri.isAcceptableOrUnknown(data['uri']!, _uriMeta),
      );
    }
    if (data.containsKey('title')) {
      context.handle(
        _titleMeta,
        title.isAcceptableOrUnknown(data['title']!, _titleMeta),
      );
    } else if (isInserting) {
      context.missing(_titleMeta);
    }
    if (data.containsKey('artist')) {
      context.handle(
        _artistMeta,
        artist.isAcceptableOrUnknown(data['artist']!, _artistMeta),
      );
    }
    if (data.containsKey('album')) {
      context.handle(
        _albumMeta,
        album.isAcceptableOrUnknown(data['album']!, _albumMeta),
      );
    }
    if (data.containsKey('composer')) {
      context.handle(
        _composerMeta,
        composer.isAcceptableOrUnknown(data['composer']!, _composerMeta),
      );
    }
    if (data.containsKey('duration_ms')) {
      context.handle(
        _durationMsMeta,
        durationMs.isAcceptableOrUnknown(data['duration_ms']!, _durationMsMeta),
      );
    }
    if (data.containsKey('mtime_ms')) {
      context.handle(
        _mtimeMsMeta,
        mtimeMs.isAcceptableOrUnknown(data['mtime_ms']!, _mtimeMsMeta),
      );
    }
    if (data.containsKey('byte_size')) {
      context.handle(
        _byteSizeMeta,
        byteSize.isAcceptableOrUnknown(data['byte_size']!, _byteSizeMeta),
      );
    }
    if (data.containsKey('audio_hash')) {
      context.handle(
        _audioHashMeta,
        audioHash.isAcceptableOrUnknown(data['audio_hash']!, _audioHashMeta),
      );
    }
    if (data.containsKey('waveform_peaks')) {
      context.handle(
        _waveformPeaksMeta,
        waveformPeaks.isAcceptableOrUnknown(
          data['waveform_peaks']!,
          _waveformPeaksMeta,
        ),
      );
    }
    if (data.containsKey('lyrics_text')) {
      context.handle(
        _lyricsTextMeta,
        lyricsText.isAcceptableOrUnknown(data['lyrics_text']!, _lyricsTextMeta),
      );
    }
    if (data.containsKey('artwork_uri')) {
      context.handle(
        _artworkUriMeta,
        artworkUri.isAcceptableOrUnknown(data['artwork_uri']!, _artworkUriMeta),
      );
    }
    if (data.containsKey('thumbnail_uri')) {
      context.handle(
        _thumbnailUriMeta,
        thumbnailUri.isAcceptableOrUnknown(
          data['thumbnail_uri']!,
          _thumbnailUriMeta,
        ),
      );
    }
    if (data.containsKey('dominant_color')) {
      context.handle(
        _dominantColorMeta,
        dominantColor.isAcceptableOrUnknown(
          data['dominant_color']!,
          _dominantColorMeta,
        ),
      );
    }
    if (data.containsKey('secondary_color')) {
      context.handle(
        _secondaryColorMeta,
        secondaryColor.isAcceptableOrUnknown(
          data['secondary_color']!,
          _secondaryColorMeta,
        ),
      );
    }
    if (data.containsKey('genre')) {
      context.handle(
        _genreMeta,
        genre.isAcceptableOrUnknown(data['genre']!, _genreMeta),
      );
    }
    if (data.containsKey('year')) {
      context.handle(
        _yearMeta,
        year.isAcceptableOrUnknown(data['year']!, _yearMeta),
      );
    }
    if (data.containsKey('track_number')) {
      context.handle(
        _trackNumberMeta,
        trackNumber.isAcceptableOrUnknown(
          data['track_number']!,
          _trackNumberMeta,
        ),
      );
    }
    if (data.containsKey('disc_number')) {
      context.handle(
        _discNumberMeta,
        discNumber.isAcceptableOrUnknown(data['disc_number']!, _discNumberMeta),
      );
    }
    if (data.containsKey('bitrate')) {
      context.handle(
        _bitrateMeta,
        bitrate.isAcceptableOrUnknown(data['bitrate']!, _bitrateMeta),
      );
    }
    if (data.containsKey('sample_rate')) {
      context.handle(
        _sampleRateMeta,
        sampleRate.isAcceptableOrUnknown(data['sample_rate']!, _sampleRateMeta),
      );
    }
    if (data.containsKey('format')) {
      context.handle(
        _formatMeta,
        format.isAcceptableOrUnknown(data['format']!, _formatMeta),
      );
    }
    if (data.containsKey('sort_key')) {
      context.handle(
        _sortKeyMeta,
        sortKey.isAcceptableOrUnknown(data['sort_key']!, _sortKeyMeta),
      );
    }
    if (data.containsKey('is_explicit')) {
      context.handle(
        _isExplicitMeta,
        isExplicit.isAcceptableOrUnknown(data['is_explicit']!, _isExplicitMeta),
      );
    }
    if (data.containsKey('added_at_ms')) {
      context.handle(
        _addedAtMsMeta,
        addedAtMs.isAcceptableOrUnknown(data['added_at_ms']!, _addedAtMsMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  TrackRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return TrackRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      sourceId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}source_id'],
      )!,
      uri: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}uri'],
      ),
      title: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}title'],
      )!,
      artist: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}artist'],
      )!,
      album: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}album'],
      ),
      composer: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}composer'],
      ),
      durationMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}duration_ms'],
      )!,
      mtimeMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}mtime_ms'],
      ),
      byteSize: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}byte_size'],
      ),
      audioHash: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}audio_hash'],
      ),
      waveformPeaks: attachedDatabase.typeMapping.read(
        DriftSqlType.blob,
        data['${effectivePrefix}waveform_peaks'],
      ),
      lyricsText: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}lyrics_text'],
      ),
      artworkUri: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}artwork_uri'],
      ),
      thumbnailUri: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}thumbnail_uri'],
      ),
      dominantColor: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}dominant_color'],
      ),
      secondaryColor: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}secondary_color'],
      ),
      genre: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}genre'],
      ),
      year: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}year'],
      ),
      trackNumber: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}track_number'],
      ),
      discNumber: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}disc_number'],
      ),
      bitrate: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}bitrate'],
      ),
      sampleRate: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}sample_rate'],
      ),
      format: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}format'],
      ),
      sortKey: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}sort_key'],
      )!,
      isExplicit: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}is_explicit'],
      )!,
      addedAtMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}added_at_ms'],
      )!,
    );
  }

  @override
  $TracksTable createAlias(String alias) {
    return $TracksTable(attachedDatabase, alias);
  }
}

class TrackRow extends DataClass implements Insertable<TrackRow> {
  final String id;
  final String sourceId;
  final String? uri;
  final String title;
  final String artist;
  final String? album;
  final String? composer;
  final int durationMs;
  final int? mtimeMs;
  final int? byteSize;
  final String? audioHash;
  final Uint8List? waveformPeaks;
  final String? lyricsText;
  final String? artworkUri;
  final String? thumbnailUri;
  final int? dominantColor;
  final int? secondaryColor;
  final String? genre;
  final int? year;
  final int? trackNumber;
  final int? discNumber;
  final int? bitrate;
  final int? sampleRate;
  final String? format;
  final String sortKey;
  final bool isExplicit;
  final int addedAtMs;
  const TrackRow({
    required this.id,
    required this.sourceId,
    this.uri,
    required this.title,
    required this.artist,
    this.album,
    this.composer,
    required this.durationMs,
    this.mtimeMs,
    this.byteSize,
    this.audioHash,
    this.waveformPeaks,
    this.lyricsText,
    this.artworkUri,
    this.thumbnailUri,
    this.dominantColor,
    this.secondaryColor,
    this.genre,
    this.year,
    this.trackNumber,
    this.discNumber,
    this.bitrate,
    this.sampleRate,
    this.format,
    required this.sortKey,
    required this.isExplicit,
    required this.addedAtMs,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['source_id'] = Variable<String>(sourceId);
    if (!nullToAbsent || uri != null) {
      map['uri'] = Variable<String>(uri);
    }
    map['title'] = Variable<String>(title);
    map['artist'] = Variable<String>(artist);
    if (!nullToAbsent || album != null) {
      map['album'] = Variable<String>(album);
    }
    if (!nullToAbsent || composer != null) {
      map['composer'] = Variable<String>(composer);
    }
    map['duration_ms'] = Variable<int>(durationMs);
    if (!nullToAbsent || mtimeMs != null) {
      map['mtime_ms'] = Variable<int>(mtimeMs);
    }
    if (!nullToAbsent || byteSize != null) {
      map['byte_size'] = Variable<int>(byteSize);
    }
    if (!nullToAbsent || audioHash != null) {
      map['audio_hash'] = Variable<String>(audioHash);
    }
    if (!nullToAbsent || waveformPeaks != null) {
      map['waveform_peaks'] = Variable<Uint8List>(waveformPeaks);
    }
    if (!nullToAbsent || lyricsText != null) {
      map['lyrics_text'] = Variable<String>(lyricsText);
    }
    if (!nullToAbsent || artworkUri != null) {
      map['artwork_uri'] = Variable<String>(artworkUri);
    }
    if (!nullToAbsent || thumbnailUri != null) {
      map['thumbnail_uri'] = Variable<String>(thumbnailUri);
    }
    if (!nullToAbsent || dominantColor != null) {
      map['dominant_color'] = Variable<int>(dominantColor);
    }
    if (!nullToAbsent || secondaryColor != null) {
      map['secondary_color'] = Variable<int>(secondaryColor);
    }
    if (!nullToAbsent || genre != null) {
      map['genre'] = Variable<String>(genre);
    }
    if (!nullToAbsent || year != null) {
      map['year'] = Variable<int>(year);
    }
    if (!nullToAbsent || trackNumber != null) {
      map['track_number'] = Variable<int>(trackNumber);
    }
    if (!nullToAbsent || discNumber != null) {
      map['disc_number'] = Variable<int>(discNumber);
    }
    if (!nullToAbsent || bitrate != null) {
      map['bitrate'] = Variable<int>(bitrate);
    }
    if (!nullToAbsent || sampleRate != null) {
      map['sample_rate'] = Variable<int>(sampleRate);
    }
    if (!nullToAbsent || format != null) {
      map['format'] = Variable<String>(format);
    }
    map['sort_key'] = Variable<String>(sortKey);
    map['is_explicit'] = Variable<bool>(isExplicit);
    map['added_at_ms'] = Variable<int>(addedAtMs);
    return map;
  }

  TracksCompanion toCompanion(bool nullToAbsent) {
    return TracksCompanion(
      id: Value(id),
      sourceId: Value(sourceId),
      uri: uri == null && nullToAbsent ? const Value.absent() : Value(uri),
      title: Value(title),
      artist: Value(artist),
      album: album == null && nullToAbsent
          ? const Value.absent()
          : Value(album),
      composer: composer == null && nullToAbsent
          ? const Value.absent()
          : Value(composer),
      durationMs: Value(durationMs),
      mtimeMs: mtimeMs == null && nullToAbsent
          ? const Value.absent()
          : Value(mtimeMs),
      byteSize: byteSize == null && nullToAbsent
          ? const Value.absent()
          : Value(byteSize),
      audioHash: audioHash == null && nullToAbsent
          ? const Value.absent()
          : Value(audioHash),
      waveformPeaks: waveformPeaks == null && nullToAbsent
          ? const Value.absent()
          : Value(waveformPeaks),
      lyricsText: lyricsText == null && nullToAbsent
          ? const Value.absent()
          : Value(lyricsText),
      artworkUri: artworkUri == null && nullToAbsent
          ? const Value.absent()
          : Value(artworkUri),
      thumbnailUri: thumbnailUri == null && nullToAbsent
          ? const Value.absent()
          : Value(thumbnailUri),
      dominantColor: dominantColor == null && nullToAbsent
          ? const Value.absent()
          : Value(dominantColor),
      secondaryColor: secondaryColor == null && nullToAbsent
          ? const Value.absent()
          : Value(secondaryColor),
      genre: genre == null && nullToAbsent
          ? const Value.absent()
          : Value(genre),
      year: year == null && nullToAbsent ? const Value.absent() : Value(year),
      trackNumber: trackNumber == null && nullToAbsent
          ? const Value.absent()
          : Value(trackNumber),
      discNumber: discNumber == null && nullToAbsent
          ? const Value.absent()
          : Value(discNumber),
      bitrate: bitrate == null && nullToAbsent
          ? const Value.absent()
          : Value(bitrate),
      sampleRate: sampleRate == null && nullToAbsent
          ? const Value.absent()
          : Value(sampleRate),
      format: format == null && nullToAbsent
          ? const Value.absent()
          : Value(format),
      sortKey: Value(sortKey),
      isExplicit: Value(isExplicit),
      addedAtMs: Value(addedAtMs),
    );
  }

  factory TrackRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return TrackRow(
      id: serializer.fromJson<String>(json['id']),
      sourceId: serializer.fromJson<String>(json['sourceId']),
      uri: serializer.fromJson<String?>(json['uri']),
      title: serializer.fromJson<String>(json['title']),
      artist: serializer.fromJson<String>(json['artist']),
      album: serializer.fromJson<String?>(json['album']),
      composer: serializer.fromJson<String?>(json['composer']),
      durationMs: serializer.fromJson<int>(json['durationMs']),
      mtimeMs: serializer.fromJson<int?>(json['mtimeMs']),
      byteSize: serializer.fromJson<int?>(json['byteSize']),
      audioHash: serializer.fromJson<String?>(json['audioHash']),
      waveformPeaks: serializer.fromJson<Uint8List?>(json['waveformPeaks']),
      lyricsText: serializer.fromJson<String?>(json['lyricsText']),
      artworkUri: serializer.fromJson<String?>(json['artworkUri']),
      thumbnailUri: serializer.fromJson<String?>(json['thumbnailUri']),
      dominantColor: serializer.fromJson<int?>(json['dominantColor']),
      secondaryColor: serializer.fromJson<int?>(json['secondaryColor']),
      genre: serializer.fromJson<String?>(json['genre']),
      year: serializer.fromJson<int?>(json['year']),
      trackNumber: serializer.fromJson<int?>(json['trackNumber']),
      discNumber: serializer.fromJson<int?>(json['discNumber']),
      bitrate: serializer.fromJson<int?>(json['bitrate']),
      sampleRate: serializer.fromJson<int?>(json['sampleRate']),
      format: serializer.fromJson<String?>(json['format']),
      sortKey: serializer.fromJson<String>(json['sortKey']),
      isExplicit: serializer.fromJson<bool>(json['isExplicit']),
      addedAtMs: serializer.fromJson<int>(json['addedAtMs']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'sourceId': serializer.toJson<String>(sourceId),
      'uri': serializer.toJson<String?>(uri),
      'title': serializer.toJson<String>(title),
      'artist': serializer.toJson<String>(artist),
      'album': serializer.toJson<String?>(album),
      'composer': serializer.toJson<String?>(composer),
      'durationMs': serializer.toJson<int>(durationMs),
      'mtimeMs': serializer.toJson<int?>(mtimeMs),
      'byteSize': serializer.toJson<int?>(byteSize),
      'audioHash': serializer.toJson<String?>(audioHash),
      'waveformPeaks': serializer.toJson<Uint8List?>(waveformPeaks),
      'lyricsText': serializer.toJson<String?>(lyricsText),
      'artworkUri': serializer.toJson<String?>(artworkUri),
      'thumbnailUri': serializer.toJson<String?>(thumbnailUri),
      'dominantColor': serializer.toJson<int?>(dominantColor),
      'secondaryColor': serializer.toJson<int?>(secondaryColor),
      'genre': serializer.toJson<String?>(genre),
      'year': serializer.toJson<int?>(year),
      'trackNumber': serializer.toJson<int?>(trackNumber),
      'discNumber': serializer.toJson<int?>(discNumber),
      'bitrate': serializer.toJson<int?>(bitrate),
      'sampleRate': serializer.toJson<int?>(sampleRate),
      'format': serializer.toJson<String?>(format),
      'sortKey': serializer.toJson<String>(sortKey),
      'isExplicit': serializer.toJson<bool>(isExplicit),
      'addedAtMs': serializer.toJson<int>(addedAtMs),
    };
  }

  TrackRow copyWith({
    String? id,
    String? sourceId,
    Value<String?> uri = const Value.absent(),
    String? title,
    String? artist,
    Value<String?> album = const Value.absent(),
    Value<String?> composer = const Value.absent(),
    int? durationMs,
    Value<int?> mtimeMs = const Value.absent(),
    Value<int?> byteSize = const Value.absent(),
    Value<String?> audioHash = const Value.absent(),
    Value<Uint8List?> waveformPeaks = const Value.absent(),
    Value<String?> lyricsText = const Value.absent(),
    Value<String?> artworkUri = const Value.absent(),
    Value<String?> thumbnailUri = const Value.absent(),
    Value<int?> dominantColor = const Value.absent(),
    Value<int?> secondaryColor = const Value.absent(),
    Value<String?> genre = const Value.absent(),
    Value<int?> year = const Value.absent(),
    Value<int?> trackNumber = const Value.absent(),
    Value<int?> discNumber = const Value.absent(),
    Value<int?> bitrate = const Value.absent(),
    Value<int?> sampleRate = const Value.absent(),
    Value<String?> format = const Value.absent(),
    String? sortKey,
    bool? isExplicit,
    int? addedAtMs,
  }) => TrackRow(
    id: id ?? this.id,
    sourceId: sourceId ?? this.sourceId,
    uri: uri.present ? uri.value : this.uri,
    title: title ?? this.title,
    artist: artist ?? this.artist,
    album: album.present ? album.value : this.album,
    composer: composer.present ? composer.value : this.composer,
    durationMs: durationMs ?? this.durationMs,
    mtimeMs: mtimeMs.present ? mtimeMs.value : this.mtimeMs,
    byteSize: byteSize.present ? byteSize.value : this.byteSize,
    audioHash: audioHash.present ? audioHash.value : this.audioHash,
    waveformPeaks: waveformPeaks.present
        ? waveformPeaks.value
        : this.waveformPeaks,
    lyricsText: lyricsText.present ? lyricsText.value : this.lyricsText,
    artworkUri: artworkUri.present ? artworkUri.value : this.artworkUri,
    thumbnailUri: thumbnailUri.present ? thumbnailUri.value : this.thumbnailUri,
    dominantColor: dominantColor.present
        ? dominantColor.value
        : this.dominantColor,
    secondaryColor: secondaryColor.present
        ? secondaryColor.value
        : this.secondaryColor,
    genre: genre.present ? genre.value : this.genre,
    year: year.present ? year.value : this.year,
    trackNumber: trackNumber.present ? trackNumber.value : this.trackNumber,
    discNumber: discNumber.present ? discNumber.value : this.discNumber,
    bitrate: bitrate.present ? bitrate.value : this.bitrate,
    sampleRate: sampleRate.present ? sampleRate.value : this.sampleRate,
    format: format.present ? format.value : this.format,
    sortKey: sortKey ?? this.sortKey,
    isExplicit: isExplicit ?? this.isExplicit,
    addedAtMs: addedAtMs ?? this.addedAtMs,
  );
  TrackRow copyWithCompanion(TracksCompanion data) {
    return TrackRow(
      id: data.id.present ? data.id.value : this.id,
      sourceId: data.sourceId.present ? data.sourceId.value : this.sourceId,
      uri: data.uri.present ? data.uri.value : this.uri,
      title: data.title.present ? data.title.value : this.title,
      artist: data.artist.present ? data.artist.value : this.artist,
      album: data.album.present ? data.album.value : this.album,
      composer: data.composer.present ? data.composer.value : this.composer,
      durationMs: data.durationMs.present
          ? data.durationMs.value
          : this.durationMs,
      mtimeMs: data.mtimeMs.present ? data.mtimeMs.value : this.mtimeMs,
      byteSize: data.byteSize.present ? data.byteSize.value : this.byteSize,
      audioHash: data.audioHash.present ? data.audioHash.value : this.audioHash,
      waveformPeaks: data.waveformPeaks.present
          ? data.waveformPeaks.value
          : this.waveformPeaks,
      lyricsText: data.lyricsText.present
          ? data.lyricsText.value
          : this.lyricsText,
      artworkUri: data.artworkUri.present
          ? data.artworkUri.value
          : this.artworkUri,
      thumbnailUri: data.thumbnailUri.present
          ? data.thumbnailUri.value
          : this.thumbnailUri,
      dominantColor: data.dominantColor.present
          ? data.dominantColor.value
          : this.dominantColor,
      secondaryColor: data.secondaryColor.present
          ? data.secondaryColor.value
          : this.secondaryColor,
      genre: data.genre.present ? data.genre.value : this.genre,
      year: data.year.present ? data.year.value : this.year,
      trackNumber: data.trackNumber.present
          ? data.trackNumber.value
          : this.trackNumber,
      discNumber: data.discNumber.present
          ? data.discNumber.value
          : this.discNumber,
      bitrate: data.bitrate.present ? data.bitrate.value : this.bitrate,
      sampleRate: data.sampleRate.present
          ? data.sampleRate.value
          : this.sampleRate,
      format: data.format.present ? data.format.value : this.format,
      sortKey: data.sortKey.present ? data.sortKey.value : this.sortKey,
      isExplicit: data.isExplicit.present
          ? data.isExplicit.value
          : this.isExplicit,
      addedAtMs: data.addedAtMs.present ? data.addedAtMs.value : this.addedAtMs,
    );
  }

  @override
  String toString() {
    return (StringBuffer('TrackRow(')
          ..write('id: $id, ')
          ..write('sourceId: $sourceId, ')
          ..write('uri: $uri, ')
          ..write('title: $title, ')
          ..write('artist: $artist, ')
          ..write('album: $album, ')
          ..write('composer: $composer, ')
          ..write('durationMs: $durationMs, ')
          ..write('mtimeMs: $mtimeMs, ')
          ..write('byteSize: $byteSize, ')
          ..write('audioHash: $audioHash, ')
          ..write('waveformPeaks: $waveformPeaks, ')
          ..write('lyricsText: $lyricsText, ')
          ..write('artworkUri: $artworkUri, ')
          ..write('thumbnailUri: $thumbnailUri, ')
          ..write('dominantColor: $dominantColor, ')
          ..write('secondaryColor: $secondaryColor, ')
          ..write('genre: $genre, ')
          ..write('year: $year, ')
          ..write('trackNumber: $trackNumber, ')
          ..write('discNumber: $discNumber, ')
          ..write('bitrate: $bitrate, ')
          ..write('sampleRate: $sampleRate, ')
          ..write('format: $format, ')
          ..write('sortKey: $sortKey, ')
          ..write('isExplicit: $isExplicit, ')
          ..write('addedAtMs: $addedAtMs')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hashAll([
    id,
    sourceId,
    uri,
    title,
    artist,
    album,
    composer,
    durationMs,
    mtimeMs,
    byteSize,
    audioHash,
    $driftBlobEquality.hash(waveformPeaks),
    lyricsText,
    artworkUri,
    thumbnailUri,
    dominantColor,
    secondaryColor,
    genre,
    year,
    trackNumber,
    discNumber,
    bitrate,
    sampleRate,
    format,
    sortKey,
    isExplicit,
    addedAtMs,
  ]);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is TrackRow &&
          other.id == this.id &&
          other.sourceId == this.sourceId &&
          other.uri == this.uri &&
          other.title == this.title &&
          other.artist == this.artist &&
          other.album == this.album &&
          other.composer == this.composer &&
          other.durationMs == this.durationMs &&
          other.mtimeMs == this.mtimeMs &&
          other.byteSize == this.byteSize &&
          other.audioHash == this.audioHash &&
          $driftBlobEquality.equals(other.waveformPeaks, this.waveformPeaks) &&
          other.lyricsText == this.lyricsText &&
          other.artworkUri == this.artworkUri &&
          other.thumbnailUri == this.thumbnailUri &&
          other.dominantColor == this.dominantColor &&
          other.secondaryColor == this.secondaryColor &&
          other.genre == this.genre &&
          other.year == this.year &&
          other.trackNumber == this.trackNumber &&
          other.discNumber == this.discNumber &&
          other.bitrate == this.bitrate &&
          other.sampleRate == this.sampleRate &&
          other.format == this.format &&
          other.sortKey == this.sortKey &&
          other.isExplicit == this.isExplicit &&
          other.addedAtMs == this.addedAtMs);
}

class TracksCompanion extends UpdateCompanion<TrackRow> {
  final Value<String> id;
  final Value<String> sourceId;
  final Value<String?> uri;
  final Value<String> title;
  final Value<String> artist;
  final Value<String?> album;
  final Value<String?> composer;
  final Value<int> durationMs;
  final Value<int?> mtimeMs;
  final Value<int?> byteSize;
  final Value<String?> audioHash;
  final Value<Uint8List?> waveformPeaks;
  final Value<String?> lyricsText;
  final Value<String?> artworkUri;
  final Value<String?> thumbnailUri;
  final Value<int?> dominantColor;
  final Value<int?> secondaryColor;
  final Value<String?> genre;
  final Value<int?> year;
  final Value<int?> trackNumber;
  final Value<int?> discNumber;
  final Value<int?> bitrate;
  final Value<int?> sampleRate;
  final Value<String?> format;
  final Value<String> sortKey;
  final Value<bool> isExplicit;
  final Value<int> addedAtMs;
  final Value<int> rowid;
  const TracksCompanion({
    this.id = const Value.absent(),
    this.sourceId = const Value.absent(),
    this.uri = const Value.absent(),
    this.title = const Value.absent(),
    this.artist = const Value.absent(),
    this.album = const Value.absent(),
    this.composer = const Value.absent(),
    this.durationMs = const Value.absent(),
    this.mtimeMs = const Value.absent(),
    this.byteSize = const Value.absent(),
    this.audioHash = const Value.absent(),
    this.waveformPeaks = const Value.absent(),
    this.lyricsText = const Value.absent(),
    this.artworkUri = const Value.absent(),
    this.thumbnailUri = const Value.absent(),
    this.dominantColor = const Value.absent(),
    this.secondaryColor = const Value.absent(),
    this.genre = const Value.absent(),
    this.year = const Value.absent(),
    this.trackNumber = const Value.absent(),
    this.discNumber = const Value.absent(),
    this.bitrate = const Value.absent(),
    this.sampleRate = const Value.absent(),
    this.format = const Value.absent(),
    this.sortKey = const Value.absent(),
    this.isExplicit = const Value.absent(),
    this.addedAtMs = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  TracksCompanion.insert({
    required String id,
    this.sourceId = const Value.absent(),
    this.uri = const Value.absent(),
    required String title,
    this.artist = const Value.absent(),
    this.album = const Value.absent(),
    this.composer = const Value.absent(),
    this.durationMs = const Value.absent(),
    this.mtimeMs = const Value.absent(),
    this.byteSize = const Value.absent(),
    this.audioHash = const Value.absent(),
    this.waveformPeaks = const Value.absent(),
    this.lyricsText = const Value.absent(),
    this.artworkUri = const Value.absent(),
    this.thumbnailUri = const Value.absent(),
    this.dominantColor = const Value.absent(),
    this.secondaryColor = const Value.absent(),
    this.genre = const Value.absent(),
    this.year = const Value.absent(),
    this.trackNumber = const Value.absent(),
    this.discNumber = const Value.absent(),
    this.bitrate = const Value.absent(),
    this.sampleRate = const Value.absent(),
    this.format = const Value.absent(),
    this.sortKey = const Value.absent(),
    this.isExplicit = const Value.absent(),
    this.addedAtMs = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       title = Value(title);
  static Insertable<TrackRow> custom({
    Expression<String>? id,
    Expression<String>? sourceId,
    Expression<String>? uri,
    Expression<String>? title,
    Expression<String>? artist,
    Expression<String>? album,
    Expression<String>? composer,
    Expression<int>? durationMs,
    Expression<int>? mtimeMs,
    Expression<int>? byteSize,
    Expression<String>? audioHash,
    Expression<Uint8List>? waveformPeaks,
    Expression<String>? lyricsText,
    Expression<String>? artworkUri,
    Expression<String>? thumbnailUri,
    Expression<int>? dominantColor,
    Expression<int>? secondaryColor,
    Expression<String>? genre,
    Expression<int>? year,
    Expression<int>? trackNumber,
    Expression<int>? discNumber,
    Expression<int>? bitrate,
    Expression<int>? sampleRate,
    Expression<String>? format,
    Expression<String>? sortKey,
    Expression<bool>? isExplicit,
    Expression<int>? addedAtMs,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (sourceId != null) 'source_id': sourceId,
      if (uri != null) 'uri': uri,
      if (title != null) 'title': title,
      if (artist != null) 'artist': artist,
      if (album != null) 'album': album,
      if (composer != null) 'composer': composer,
      if (durationMs != null) 'duration_ms': durationMs,
      if (mtimeMs != null) 'mtime_ms': mtimeMs,
      if (byteSize != null) 'byte_size': byteSize,
      if (audioHash != null) 'audio_hash': audioHash,
      if (waveformPeaks != null) 'waveform_peaks': waveformPeaks,
      if (lyricsText != null) 'lyrics_text': lyricsText,
      if (artworkUri != null) 'artwork_uri': artworkUri,
      if (thumbnailUri != null) 'thumbnail_uri': thumbnailUri,
      if (dominantColor != null) 'dominant_color': dominantColor,
      if (secondaryColor != null) 'secondary_color': secondaryColor,
      if (genre != null) 'genre': genre,
      if (year != null) 'year': year,
      if (trackNumber != null) 'track_number': trackNumber,
      if (discNumber != null) 'disc_number': discNumber,
      if (bitrate != null) 'bitrate': bitrate,
      if (sampleRate != null) 'sample_rate': sampleRate,
      if (format != null) 'format': format,
      if (sortKey != null) 'sort_key': sortKey,
      if (isExplicit != null) 'is_explicit': isExplicit,
      if (addedAtMs != null) 'added_at_ms': addedAtMs,
      if (rowid != null) 'rowid': rowid,
    });
  }

  TracksCompanion copyWith({
    Value<String>? id,
    Value<String>? sourceId,
    Value<String?>? uri,
    Value<String>? title,
    Value<String>? artist,
    Value<String?>? album,
    Value<String?>? composer,
    Value<int>? durationMs,
    Value<int?>? mtimeMs,
    Value<int?>? byteSize,
    Value<String?>? audioHash,
    Value<Uint8List?>? waveformPeaks,
    Value<String?>? lyricsText,
    Value<String?>? artworkUri,
    Value<String?>? thumbnailUri,
    Value<int?>? dominantColor,
    Value<int?>? secondaryColor,
    Value<String?>? genre,
    Value<int?>? year,
    Value<int?>? trackNumber,
    Value<int?>? discNumber,
    Value<int?>? bitrate,
    Value<int?>? sampleRate,
    Value<String?>? format,
    Value<String>? sortKey,
    Value<bool>? isExplicit,
    Value<int>? addedAtMs,
    Value<int>? rowid,
  }) {
    return TracksCompanion(
      id: id ?? this.id,
      sourceId: sourceId ?? this.sourceId,
      uri: uri ?? this.uri,
      title: title ?? this.title,
      artist: artist ?? this.artist,
      album: album ?? this.album,
      composer: composer ?? this.composer,
      durationMs: durationMs ?? this.durationMs,
      mtimeMs: mtimeMs ?? this.mtimeMs,
      byteSize: byteSize ?? this.byteSize,
      audioHash: audioHash ?? this.audioHash,
      waveformPeaks: waveformPeaks ?? this.waveformPeaks,
      lyricsText: lyricsText ?? this.lyricsText,
      artworkUri: artworkUri ?? this.artworkUri,
      thumbnailUri: thumbnailUri ?? this.thumbnailUri,
      dominantColor: dominantColor ?? this.dominantColor,
      secondaryColor: secondaryColor ?? this.secondaryColor,
      genre: genre ?? this.genre,
      year: year ?? this.year,
      trackNumber: trackNumber ?? this.trackNumber,
      discNumber: discNumber ?? this.discNumber,
      bitrate: bitrate ?? this.bitrate,
      sampleRate: sampleRate ?? this.sampleRate,
      format: format ?? this.format,
      sortKey: sortKey ?? this.sortKey,
      isExplicit: isExplicit ?? this.isExplicit,
      addedAtMs: addedAtMs ?? this.addedAtMs,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (sourceId.present) {
      map['source_id'] = Variable<String>(sourceId.value);
    }
    if (uri.present) {
      map['uri'] = Variable<String>(uri.value);
    }
    if (title.present) {
      map['title'] = Variable<String>(title.value);
    }
    if (artist.present) {
      map['artist'] = Variable<String>(artist.value);
    }
    if (album.present) {
      map['album'] = Variable<String>(album.value);
    }
    if (composer.present) {
      map['composer'] = Variable<String>(composer.value);
    }
    if (durationMs.present) {
      map['duration_ms'] = Variable<int>(durationMs.value);
    }
    if (mtimeMs.present) {
      map['mtime_ms'] = Variable<int>(mtimeMs.value);
    }
    if (byteSize.present) {
      map['byte_size'] = Variable<int>(byteSize.value);
    }
    if (audioHash.present) {
      map['audio_hash'] = Variable<String>(audioHash.value);
    }
    if (waveformPeaks.present) {
      map['waveform_peaks'] = Variable<Uint8List>(waveformPeaks.value);
    }
    if (lyricsText.present) {
      map['lyrics_text'] = Variable<String>(lyricsText.value);
    }
    if (artworkUri.present) {
      map['artwork_uri'] = Variable<String>(artworkUri.value);
    }
    if (thumbnailUri.present) {
      map['thumbnail_uri'] = Variable<String>(thumbnailUri.value);
    }
    if (dominantColor.present) {
      map['dominant_color'] = Variable<int>(dominantColor.value);
    }
    if (secondaryColor.present) {
      map['secondary_color'] = Variable<int>(secondaryColor.value);
    }
    if (genre.present) {
      map['genre'] = Variable<String>(genre.value);
    }
    if (year.present) {
      map['year'] = Variable<int>(year.value);
    }
    if (trackNumber.present) {
      map['track_number'] = Variable<int>(trackNumber.value);
    }
    if (discNumber.present) {
      map['disc_number'] = Variable<int>(discNumber.value);
    }
    if (bitrate.present) {
      map['bitrate'] = Variable<int>(bitrate.value);
    }
    if (sampleRate.present) {
      map['sample_rate'] = Variable<int>(sampleRate.value);
    }
    if (format.present) {
      map['format'] = Variable<String>(format.value);
    }
    if (sortKey.present) {
      map['sort_key'] = Variable<String>(sortKey.value);
    }
    if (isExplicit.present) {
      map['is_explicit'] = Variable<bool>(isExplicit.value);
    }
    if (addedAtMs.present) {
      map['added_at_ms'] = Variable<int>(addedAtMs.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('TracksCompanion(')
          ..write('id: $id, ')
          ..write('sourceId: $sourceId, ')
          ..write('uri: $uri, ')
          ..write('title: $title, ')
          ..write('artist: $artist, ')
          ..write('album: $album, ')
          ..write('composer: $composer, ')
          ..write('durationMs: $durationMs, ')
          ..write('mtimeMs: $mtimeMs, ')
          ..write('byteSize: $byteSize, ')
          ..write('audioHash: $audioHash, ')
          ..write('waveformPeaks: $waveformPeaks, ')
          ..write('lyricsText: $lyricsText, ')
          ..write('artworkUri: $artworkUri, ')
          ..write('thumbnailUri: $thumbnailUri, ')
          ..write('dominantColor: $dominantColor, ')
          ..write('secondaryColor: $secondaryColor, ')
          ..write('genre: $genre, ')
          ..write('year: $year, ')
          ..write('trackNumber: $trackNumber, ')
          ..write('discNumber: $discNumber, ')
          ..write('bitrate: $bitrate, ')
          ..write('sampleRate: $sampleRate, ')
          ..write('format: $format, ')
          ..write('sortKey: $sortKey, ')
          ..write('isExplicit: $isExplicit, ')
          ..write('addedAtMs: $addedAtMs, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $QueueEntriesTable extends QueueEntries
    with TableInfo<$QueueEntriesTable, QueueEntryRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $QueueEntriesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _positionIndexMeta = const VerificationMeta(
    'positionIndex',
  );
  @override
  late final GeneratedColumn<int> positionIndex = GeneratedColumn<int>(
    'position_index',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _trackIdMeta = const VerificationMeta(
    'trackId',
  );
  @override
  late final GeneratedColumn<String> trackId = GeneratedColumn<String>(
    'track_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    $customConstraints: 'NOT NULL REFERENCES tracks (id) ON DELETE CASCADE',
  );
  @override
  List<GeneratedColumn> get $columns => [positionIndex, trackId];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'queue_entries';
  @override
  VerificationContext validateIntegrity(
    Insertable<QueueEntryRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('position_index')) {
      context.handle(
        _positionIndexMeta,
        positionIndex.isAcceptableOrUnknown(
          data['position_index']!,
          _positionIndexMeta,
        ),
      );
    }
    if (data.containsKey('track_id')) {
      context.handle(
        _trackIdMeta,
        trackId.isAcceptableOrUnknown(data['track_id']!, _trackIdMeta),
      );
    } else if (isInserting) {
      context.missing(_trackIdMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {positionIndex};
  @override
  QueueEntryRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return QueueEntryRow(
      positionIndex: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}position_index'],
      )!,
      trackId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}track_id'],
      )!,
    );
  }

  @override
  $QueueEntriesTable createAlias(String alias) {
    return $QueueEntriesTable(attachedDatabase, alias);
  }
}

class QueueEntryRow extends DataClass implements Insertable<QueueEntryRow> {
  final int positionIndex;
  final String trackId;
  const QueueEntryRow({required this.positionIndex, required this.trackId});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['position_index'] = Variable<int>(positionIndex);
    map['track_id'] = Variable<String>(trackId);
    return map;
  }

  QueueEntriesCompanion toCompanion(bool nullToAbsent) {
    return QueueEntriesCompanion(
      positionIndex: Value(positionIndex),
      trackId: Value(trackId),
    );
  }

  factory QueueEntryRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return QueueEntryRow(
      positionIndex: serializer.fromJson<int>(json['positionIndex']),
      trackId: serializer.fromJson<String>(json['trackId']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'positionIndex': serializer.toJson<int>(positionIndex),
      'trackId': serializer.toJson<String>(trackId),
    };
  }

  QueueEntryRow copyWith({int? positionIndex, String? trackId}) =>
      QueueEntryRow(
        positionIndex: positionIndex ?? this.positionIndex,
        trackId: trackId ?? this.trackId,
      );
  QueueEntryRow copyWithCompanion(QueueEntriesCompanion data) {
    return QueueEntryRow(
      positionIndex: data.positionIndex.present
          ? data.positionIndex.value
          : this.positionIndex,
      trackId: data.trackId.present ? data.trackId.value : this.trackId,
    );
  }

  @override
  String toString() {
    return (StringBuffer('QueueEntryRow(')
          ..write('positionIndex: $positionIndex, ')
          ..write('trackId: $trackId')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(positionIndex, trackId);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is QueueEntryRow &&
          other.positionIndex == this.positionIndex &&
          other.trackId == this.trackId);
}

class QueueEntriesCompanion extends UpdateCompanion<QueueEntryRow> {
  final Value<int> positionIndex;
  final Value<String> trackId;
  const QueueEntriesCompanion({
    this.positionIndex = const Value.absent(),
    this.trackId = const Value.absent(),
  });
  QueueEntriesCompanion.insert({
    this.positionIndex = const Value.absent(),
    required String trackId,
  }) : trackId = Value(trackId);
  static Insertable<QueueEntryRow> custom({
    Expression<int>? positionIndex,
    Expression<String>? trackId,
  }) {
    return RawValuesInsertable({
      if (positionIndex != null) 'position_index': positionIndex,
      if (trackId != null) 'track_id': trackId,
    });
  }

  QueueEntriesCompanion copyWith({
    Value<int>? positionIndex,
    Value<String>? trackId,
  }) {
    return QueueEntriesCompanion(
      positionIndex: positionIndex ?? this.positionIndex,
      trackId: trackId ?? this.trackId,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (positionIndex.present) {
      map['position_index'] = Variable<int>(positionIndex.value);
    }
    if (trackId.present) {
      map['track_id'] = Variable<String>(trackId.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('QueueEntriesCompanion(')
          ..write('positionIndex: $positionIndex, ')
          ..write('trackId: $trackId')
          ..write(')'))
        .toString();
  }
}

class $PlaybackSessionsTable extends PlaybackSessions
    with TableInfo<$PlaybackSessionsTable, PlaybackSessionRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $PlaybackSessionsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _singletonIdMeta = const VerificationMeta(
    'singletonId',
  );
  @override
  late final GeneratedColumn<int> singletonId = GeneratedColumn<int>(
    'singleton_id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(1),
  );
  static const VerificationMeta _activeIndexMeta = const VerificationMeta(
    'activeIndex',
  );
  @override
  late final GeneratedColumn<int> activeIndex = GeneratedColumn<int>(
    'active_index',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _positionMsMeta = const VerificationMeta(
    'positionMs',
  );
  @override
  late final GeneratedColumn<int> positionMs = GeneratedColumn<int>(
    'position_ms',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _shuffleEnabledMeta = const VerificationMeta(
    'shuffleEnabled',
  );
  @override
  late final GeneratedColumn<bool> shuffleEnabled = GeneratedColumn<bool>(
    'shuffle_enabled',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("shuffle_enabled" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  @override
  late final GeneratedColumnWithTypeConverter<RepeatMode, int> repeatMode =
      GeneratedColumn<int>(
        'repeat_mode',
        aliasedName,
        false,
        type: DriftSqlType.int,
        requiredDuringInsert: true,
      ).withConverter<RepeatMode>($PlaybackSessionsTable.$converterrepeatMode);
  static const VerificationMeta _updatedAtMsMeta = const VerificationMeta(
    'updatedAtMs',
  );
  @override
  late final GeneratedColumn<int> updatedAtMs = GeneratedColumn<int>(
    'updated_at_ms',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    singletonId,
    activeIndex,
    positionMs,
    shuffleEnabled,
    repeatMode,
    updatedAtMs,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'playback_session';
  @override
  VerificationContext validateIntegrity(
    Insertable<PlaybackSessionRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('singleton_id')) {
      context.handle(
        _singletonIdMeta,
        singletonId.isAcceptableOrUnknown(
          data['singleton_id']!,
          _singletonIdMeta,
        ),
      );
    }
    if (data.containsKey('active_index')) {
      context.handle(
        _activeIndexMeta,
        activeIndex.isAcceptableOrUnknown(
          data['active_index']!,
          _activeIndexMeta,
        ),
      );
    }
    if (data.containsKey('position_ms')) {
      context.handle(
        _positionMsMeta,
        positionMs.isAcceptableOrUnknown(data['position_ms']!, _positionMsMeta),
      );
    }
    if (data.containsKey('shuffle_enabled')) {
      context.handle(
        _shuffleEnabledMeta,
        shuffleEnabled.isAcceptableOrUnknown(
          data['shuffle_enabled']!,
          _shuffleEnabledMeta,
        ),
      );
    }
    if (data.containsKey('updated_at_ms')) {
      context.handle(
        _updatedAtMsMeta,
        updatedAtMs.isAcceptableOrUnknown(
          data['updated_at_ms']!,
          _updatedAtMsMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_updatedAtMsMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {singletonId};
  @override
  PlaybackSessionRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return PlaybackSessionRow(
      singletonId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}singleton_id'],
      )!,
      activeIndex: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}active_index'],
      )!,
      positionMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}position_ms'],
      )!,
      shuffleEnabled: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}shuffle_enabled'],
      )!,
      repeatMode: $PlaybackSessionsTable.$converterrepeatMode.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.int,
          data['${effectivePrefix}repeat_mode'],
        )!,
      ),
      updatedAtMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}updated_at_ms'],
      )!,
    );
  }

  @override
  $PlaybackSessionsTable createAlias(String alias) {
    return $PlaybackSessionsTable(attachedDatabase, alias);
  }

  static JsonTypeConverter2<RepeatMode, int, int> $converterrepeatMode =
      const EnumIndexConverter<RepeatMode>(RepeatMode.values);
}

class PlaybackSessionRow extends DataClass
    implements Insertable<PlaybackSessionRow> {
  final int singletonId;
  final int activeIndex;
  final int positionMs;
  final bool shuffleEnabled;
  final RepeatMode repeatMode;
  final int updatedAtMs;
  const PlaybackSessionRow({
    required this.singletonId,
    required this.activeIndex,
    required this.positionMs,
    required this.shuffleEnabled,
    required this.repeatMode,
    required this.updatedAtMs,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['singleton_id'] = Variable<int>(singletonId);
    map['active_index'] = Variable<int>(activeIndex);
    map['position_ms'] = Variable<int>(positionMs);
    map['shuffle_enabled'] = Variable<bool>(shuffleEnabled);
    {
      map['repeat_mode'] = Variable<int>(
        $PlaybackSessionsTable.$converterrepeatMode.toSql(repeatMode),
      );
    }
    map['updated_at_ms'] = Variable<int>(updatedAtMs);
    return map;
  }

  PlaybackSessionsCompanion toCompanion(bool nullToAbsent) {
    return PlaybackSessionsCompanion(
      singletonId: Value(singletonId),
      activeIndex: Value(activeIndex),
      positionMs: Value(positionMs),
      shuffleEnabled: Value(shuffleEnabled),
      repeatMode: Value(repeatMode),
      updatedAtMs: Value(updatedAtMs),
    );
  }

  factory PlaybackSessionRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return PlaybackSessionRow(
      singletonId: serializer.fromJson<int>(json['singletonId']),
      activeIndex: serializer.fromJson<int>(json['activeIndex']),
      positionMs: serializer.fromJson<int>(json['positionMs']),
      shuffleEnabled: serializer.fromJson<bool>(json['shuffleEnabled']),
      repeatMode: $PlaybackSessionsTable.$converterrepeatMode.fromJson(
        serializer.fromJson<int>(json['repeatMode']),
      ),
      updatedAtMs: serializer.fromJson<int>(json['updatedAtMs']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'singletonId': serializer.toJson<int>(singletonId),
      'activeIndex': serializer.toJson<int>(activeIndex),
      'positionMs': serializer.toJson<int>(positionMs),
      'shuffleEnabled': serializer.toJson<bool>(shuffleEnabled),
      'repeatMode': serializer.toJson<int>(
        $PlaybackSessionsTable.$converterrepeatMode.toJson(repeatMode),
      ),
      'updatedAtMs': serializer.toJson<int>(updatedAtMs),
    };
  }

  PlaybackSessionRow copyWith({
    int? singletonId,
    int? activeIndex,
    int? positionMs,
    bool? shuffleEnabled,
    RepeatMode? repeatMode,
    int? updatedAtMs,
  }) => PlaybackSessionRow(
    singletonId: singletonId ?? this.singletonId,
    activeIndex: activeIndex ?? this.activeIndex,
    positionMs: positionMs ?? this.positionMs,
    shuffleEnabled: shuffleEnabled ?? this.shuffleEnabled,
    repeatMode: repeatMode ?? this.repeatMode,
    updatedAtMs: updatedAtMs ?? this.updatedAtMs,
  );
  PlaybackSessionRow copyWithCompanion(PlaybackSessionsCompanion data) {
    return PlaybackSessionRow(
      singletonId: data.singletonId.present
          ? data.singletonId.value
          : this.singletonId,
      activeIndex: data.activeIndex.present
          ? data.activeIndex.value
          : this.activeIndex,
      positionMs: data.positionMs.present
          ? data.positionMs.value
          : this.positionMs,
      shuffleEnabled: data.shuffleEnabled.present
          ? data.shuffleEnabled.value
          : this.shuffleEnabled,
      repeatMode: data.repeatMode.present
          ? data.repeatMode.value
          : this.repeatMode,
      updatedAtMs: data.updatedAtMs.present
          ? data.updatedAtMs.value
          : this.updatedAtMs,
    );
  }

  @override
  String toString() {
    return (StringBuffer('PlaybackSessionRow(')
          ..write('singletonId: $singletonId, ')
          ..write('activeIndex: $activeIndex, ')
          ..write('positionMs: $positionMs, ')
          ..write('shuffleEnabled: $shuffleEnabled, ')
          ..write('repeatMode: $repeatMode, ')
          ..write('updatedAtMs: $updatedAtMs')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    singletonId,
    activeIndex,
    positionMs,
    shuffleEnabled,
    repeatMode,
    updatedAtMs,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is PlaybackSessionRow &&
          other.singletonId == this.singletonId &&
          other.activeIndex == this.activeIndex &&
          other.positionMs == this.positionMs &&
          other.shuffleEnabled == this.shuffleEnabled &&
          other.repeatMode == this.repeatMode &&
          other.updatedAtMs == this.updatedAtMs);
}

class PlaybackSessionsCompanion extends UpdateCompanion<PlaybackSessionRow> {
  final Value<int> singletonId;
  final Value<int> activeIndex;
  final Value<int> positionMs;
  final Value<bool> shuffleEnabled;
  final Value<RepeatMode> repeatMode;
  final Value<int> updatedAtMs;
  const PlaybackSessionsCompanion({
    this.singletonId = const Value.absent(),
    this.activeIndex = const Value.absent(),
    this.positionMs = const Value.absent(),
    this.shuffleEnabled = const Value.absent(),
    this.repeatMode = const Value.absent(),
    this.updatedAtMs = const Value.absent(),
  });
  PlaybackSessionsCompanion.insert({
    this.singletonId = const Value.absent(),
    this.activeIndex = const Value.absent(),
    this.positionMs = const Value.absent(),
    this.shuffleEnabled = const Value.absent(),
    required RepeatMode repeatMode,
    required int updatedAtMs,
  }) : repeatMode = Value(repeatMode),
       updatedAtMs = Value(updatedAtMs);
  static Insertable<PlaybackSessionRow> custom({
    Expression<int>? singletonId,
    Expression<int>? activeIndex,
    Expression<int>? positionMs,
    Expression<bool>? shuffleEnabled,
    Expression<int>? repeatMode,
    Expression<int>? updatedAtMs,
  }) {
    return RawValuesInsertable({
      if (singletonId != null) 'singleton_id': singletonId,
      if (activeIndex != null) 'active_index': activeIndex,
      if (positionMs != null) 'position_ms': positionMs,
      if (shuffleEnabled != null) 'shuffle_enabled': shuffleEnabled,
      if (repeatMode != null) 'repeat_mode': repeatMode,
      if (updatedAtMs != null) 'updated_at_ms': updatedAtMs,
    });
  }

  PlaybackSessionsCompanion copyWith({
    Value<int>? singletonId,
    Value<int>? activeIndex,
    Value<int>? positionMs,
    Value<bool>? shuffleEnabled,
    Value<RepeatMode>? repeatMode,
    Value<int>? updatedAtMs,
  }) {
    return PlaybackSessionsCompanion(
      singletonId: singletonId ?? this.singletonId,
      activeIndex: activeIndex ?? this.activeIndex,
      positionMs: positionMs ?? this.positionMs,
      shuffleEnabled: shuffleEnabled ?? this.shuffleEnabled,
      repeatMode: repeatMode ?? this.repeatMode,
      updatedAtMs: updatedAtMs ?? this.updatedAtMs,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (singletonId.present) {
      map['singleton_id'] = Variable<int>(singletonId.value);
    }
    if (activeIndex.present) {
      map['active_index'] = Variable<int>(activeIndex.value);
    }
    if (positionMs.present) {
      map['position_ms'] = Variable<int>(positionMs.value);
    }
    if (shuffleEnabled.present) {
      map['shuffle_enabled'] = Variable<bool>(shuffleEnabled.value);
    }
    if (repeatMode.present) {
      map['repeat_mode'] = Variable<int>(
        $PlaybackSessionsTable.$converterrepeatMode.toSql(repeatMode.value),
      );
    }
    if (updatedAtMs.present) {
      map['updated_at_ms'] = Variable<int>(updatedAtMs.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('PlaybackSessionsCompanion(')
          ..write('singletonId: $singletonId, ')
          ..write('activeIndex: $activeIndex, ')
          ..write('positionMs: $positionMs, ')
          ..write('shuffleEnabled: $shuffleEnabled, ')
          ..write('repeatMode: $repeatMode, ')
          ..write('updatedAtMs: $updatedAtMs')
          ..write(')'))
        .toString();
  }
}

class $LyricsCacheTable extends LyricsCache
    with TableInfo<$LyricsCacheTable, LyricsCacheRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $LyricsCacheTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _trackSignatureMeta = const VerificationMeta(
    'trackSignature',
  );
  @override
  late final GeneratedColumn<String> trackSignature = GeneratedColumn<String>(
    'track_signature',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _trackIdMeta = const VerificationMeta(
    'trackId',
  );
  @override
  late final GeneratedColumn<String> trackId = GeneratedColumn<String>(
    'track_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _sourceIdMeta = const VerificationMeta(
    'sourceId',
  );
  @override
  late final GeneratedColumn<String> sourceId = GeneratedColumn<String>(
    'source_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _payloadJsonMeta = const VerificationMeta(
    'payloadJson',
  );
  @override
  late final GeneratedColumn<String> payloadJson = GeneratedColumn<String>(
    'payload_json',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _notFoundAtMsMeta = const VerificationMeta(
    'notFoundAtMs',
  );
  @override
  late final GeneratedColumn<int> notFoundAtMs = GeneratedColumn<int>(
    'not_found_at_ms',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _updatedAtMsMeta = const VerificationMeta(
    'updatedAtMs',
  );
  @override
  late final GeneratedColumn<int> updatedAtMs = GeneratedColumn<int>(
    'updated_at_ms',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    trackSignature,
    trackId,
    sourceId,
    payloadJson,
    notFoundAtMs,
    updatedAtMs,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'lyrics_cache';
  @override
  VerificationContext validateIntegrity(
    Insertable<LyricsCacheRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('track_signature')) {
      context.handle(
        _trackSignatureMeta,
        trackSignature.isAcceptableOrUnknown(
          data['track_signature']!,
          _trackSignatureMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_trackSignatureMeta);
    }
    if (data.containsKey('track_id')) {
      context.handle(
        _trackIdMeta,
        trackId.isAcceptableOrUnknown(data['track_id']!, _trackIdMeta),
      );
    } else if (isInserting) {
      context.missing(_trackIdMeta);
    }
    if (data.containsKey('source_id')) {
      context.handle(
        _sourceIdMeta,
        sourceId.isAcceptableOrUnknown(data['source_id']!, _sourceIdMeta),
      );
    } else if (isInserting) {
      context.missing(_sourceIdMeta);
    }
    if (data.containsKey('payload_json')) {
      context.handle(
        _payloadJsonMeta,
        payloadJson.isAcceptableOrUnknown(
          data['payload_json']!,
          _payloadJsonMeta,
        ),
      );
    }
    if (data.containsKey('not_found_at_ms')) {
      context.handle(
        _notFoundAtMsMeta,
        notFoundAtMs.isAcceptableOrUnknown(
          data['not_found_at_ms']!,
          _notFoundAtMsMeta,
        ),
      );
    }
    if (data.containsKey('updated_at_ms')) {
      context.handle(
        _updatedAtMsMeta,
        updatedAtMs.isAcceptableOrUnknown(
          data['updated_at_ms']!,
          _updatedAtMsMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_updatedAtMsMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {trackSignature};
  @override
  LyricsCacheRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return LyricsCacheRow(
      trackSignature: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}track_signature'],
      )!,
      trackId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}track_id'],
      )!,
      sourceId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}source_id'],
      )!,
      payloadJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}payload_json'],
      ),
      notFoundAtMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}not_found_at_ms'],
      ),
      updatedAtMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}updated_at_ms'],
      )!,
    );
  }

  @override
  $LyricsCacheTable createAlias(String alias) {
    return $LyricsCacheTable(attachedDatabase, alias);
  }
}

class LyricsCacheRow extends DataClass implements Insertable<LyricsCacheRow> {
  final String trackSignature;
  final String trackId;
  final String sourceId;
  final String? payloadJson;
  final int? notFoundAtMs;
  final int updatedAtMs;
  const LyricsCacheRow({
    required this.trackSignature,
    required this.trackId,
    required this.sourceId,
    this.payloadJson,
    this.notFoundAtMs,
    required this.updatedAtMs,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['track_signature'] = Variable<String>(trackSignature);
    map['track_id'] = Variable<String>(trackId);
    map['source_id'] = Variable<String>(sourceId);
    if (!nullToAbsent || payloadJson != null) {
      map['payload_json'] = Variable<String>(payloadJson);
    }
    if (!nullToAbsent || notFoundAtMs != null) {
      map['not_found_at_ms'] = Variable<int>(notFoundAtMs);
    }
    map['updated_at_ms'] = Variable<int>(updatedAtMs);
    return map;
  }

  LyricsCacheCompanion toCompanion(bool nullToAbsent) {
    return LyricsCacheCompanion(
      trackSignature: Value(trackSignature),
      trackId: Value(trackId),
      sourceId: Value(sourceId),
      payloadJson: payloadJson == null && nullToAbsent
          ? const Value.absent()
          : Value(payloadJson),
      notFoundAtMs: notFoundAtMs == null && nullToAbsent
          ? const Value.absent()
          : Value(notFoundAtMs),
      updatedAtMs: Value(updatedAtMs),
    );
  }

  factory LyricsCacheRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return LyricsCacheRow(
      trackSignature: serializer.fromJson<String>(json['trackSignature']),
      trackId: serializer.fromJson<String>(json['trackId']),
      sourceId: serializer.fromJson<String>(json['sourceId']),
      payloadJson: serializer.fromJson<String?>(json['payloadJson']),
      notFoundAtMs: serializer.fromJson<int?>(json['notFoundAtMs']),
      updatedAtMs: serializer.fromJson<int>(json['updatedAtMs']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'trackSignature': serializer.toJson<String>(trackSignature),
      'trackId': serializer.toJson<String>(trackId),
      'sourceId': serializer.toJson<String>(sourceId),
      'payloadJson': serializer.toJson<String?>(payloadJson),
      'notFoundAtMs': serializer.toJson<int?>(notFoundAtMs),
      'updatedAtMs': serializer.toJson<int>(updatedAtMs),
    };
  }

  LyricsCacheRow copyWith({
    String? trackSignature,
    String? trackId,
    String? sourceId,
    Value<String?> payloadJson = const Value.absent(),
    Value<int?> notFoundAtMs = const Value.absent(),
    int? updatedAtMs,
  }) => LyricsCacheRow(
    trackSignature: trackSignature ?? this.trackSignature,
    trackId: trackId ?? this.trackId,
    sourceId: sourceId ?? this.sourceId,
    payloadJson: payloadJson.present ? payloadJson.value : this.payloadJson,
    notFoundAtMs: notFoundAtMs.present ? notFoundAtMs.value : this.notFoundAtMs,
    updatedAtMs: updatedAtMs ?? this.updatedAtMs,
  );
  LyricsCacheRow copyWithCompanion(LyricsCacheCompanion data) {
    return LyricsCacheRow(
      trackSignature: data.trackSignature.present
          ? data.trackSignature.value
          : this.trackSignature,
      trackId: data.trackId.present ? data.trackId.value : this.trackId,
      sourceId: data.sourceId.present ? data.sourceId.value : this.sourceId,
      payloadJson: data.payloadJson.present
          ? data.payloadJson.value
          : this.payloadJson,
      notFoundAtMs: data.notFoundAtMs.present
          ? data.notFoundAtMs.value
          : this.notFoundAtMs,
      updatedAtMs: data.updatedAtMs.present
          ? data.updatedAtMs.value
          : this.updatedAtMs,
    );
  }

  @override
  String toString() {
    return (StringBuffer('LyricsCacheRow(')
          ..write('trackSignature: $trackSignature, ')
          ..write('trackId: $trackId, ')
          ..write('sourceId: $sourceId, ')
          ..write('payloadJson: $payloadJson, ')
          ..write('notFoundAtMs: $notFoundAtMs, ')
          ..write('updatedAtMs: $updatedAtMs')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    trackSignature,
    trackId,
    sourceId,
    payloadJson,
    notFoundAtMs,
    updatedAtMs,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is LyricsCacheRow &&
          other.trackSignature == this.trackSignature &&
          other.trackId == this.trackId &&
          other.sourceId == this.sourceId &&
          other.payloadJson == this.payloadJson &&
          other.notFoundAtMs == this.notFoundAtMs &&
          other.updatedAtMs == this.updatedAtMs);
}

class LyricsCacheCompanion extends UpdateCompanion<LyricsCacheRow> {
  final Value<String> trackSignature;
  final Value<String> trackId;
  final Value<String> sourceId;
  final Value<String?> payloadJson;
  final Value<int?> notFoundAtMs;
  final Value<int> updatedAtMs;
  final Value<int> rowid;
  const LyricsCacheCompanion({
    this.trackSignature = const Value.absent(),
    this.trackId = const Value.absent(),
    this.sourceId = const Value.absent(),
    this.payloadJson = const Value.absent(),
    this.notFoundAtMs = const Value.absent(),
    this.updatedAtMs = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  LyricsCacheCompanion.insert({
    required String trackSignature,
    required String trackId,
    required String sourceId,
    this.payloadJson = const Value.absent(),
    this.notFoundAtMs = const Value.absent(),
    required int updatedAtMs,
    this.rowid = const Value.absent(),
  }) : trackSignature = Value(trackSignature),
       trackId = Value(trackId),
       sourceId = Value(sourceId),
       updatedAtMs = Value(updatedAtMs);
  static Insertable<LyricsCacheRow> custom({
    Expression<String>? trackSignature,
    Expression<String>? trackId,
    Expression<String>? sourceId,
    Expression<String>? payloadJson,
    Expression<int>? notFoundAtMs,
    Expression<int>? updatedAtMs,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (trackSignature != null) 'track_signature': trackSignature,
      if (trackId != null) 'track_id': trackId,
      if (sourceId != null) 'source_id': sourceId,
      if (payloadJson != null) 'payload_json': payloadJson,
      if (notFoundAtMs != null) 'not_found_at_ms': notFoundAtMs,
      if (updatedAtMs != null) 'updated_at_ms': updatedAtMs,
      if (rowid != null) 'rowid': rowid,
    });
  }

  LyricsCacheCompanion copyWith({
    Value<String>? trackSignature,
    Value<String>? trackId,
    Value<String>? sourceId,
    Value<String?>? payloadJson,
    Value<int?>? notFoundAtMs,
    Value<int>? updatedAtMs,
    Value<int>? rowid,
  }) {
    return LyricsCacheCompanion(
      trackSignature: trackSignature ?? this.trackSignature,
      trackId: trackId ?? this.trackId,
      sourceId: sourceId ?? this.sourceId,
      payloadJson: payloadJson ?? this.payloadJson,
      notFoundAtMs: notFoundAtMs ?? this.notFoundAtMs,
      updatedAtMs: updatedAtMs ?? this.updatedAtMs,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (trackSignature.present) {
      map['track_signature'] = Variable<String>(trackSignature.value);
    }
    if (trackId.present) {
      map['track_id'] = Variable<String>(trackId.value);
    }
    if (sourceId.present) {
      map['source_id'] = Variable<String>(sourceId.value);
    }
    if (payloadJson.present) {
      map['payload_json'] = Variable<String>(payloadJson.value);
    }
    if (notFoundAtMs.present) {
      map['not_found_at_ms'] = Variable<int>(notFoundAtMs.value);
    }
    if (updatedAtMs.present) {
      map['updated_at_ms'] = Variable<int>(updatedAtMs.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('LyricsCacheCompanion(')
          ..write('trackSignature: $trackSignature, ')
          ..write('trackId: $trackId, ')
          ..write('sourceId: $sourceId, ')
          ..write('payloadJson: $payloadJson, ')
          ..write('notFoundAtMs: $notFoundAtMs, ')
          ..write('updatedAtMs: $updatedAtMs, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $ScrobbleOutboxTable extends ScrobbleOutbox
    with TableInfo<$ScrobbleOutboxTable, ScrobbleRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $ScrobbleOutboxTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
    'id',
    aliasedName,
    false,
    hasAutoIncrement: true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'PRIMARY KEY AUTOINCREMENT',
    ),
  );
  static const VerificationMeta _trackIdMeta = const VerificationMeta(
    'trackId',
  );
  @override
  late final GeneratedColumn<String> trackId = GeneratedColumn<String>(
    'track_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _sourceIdMeta = const VerificationMeta(
    'sourceId',
  );
  @override
  late final GeneratedColumn<String> sourceId = GeneratedColumn<String>(
    'source_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _playedAtMsMeta = const VerificationMeta(
    'playedAtMs',
  );
  @override
  late final GeneratedColumn<int> playedAtMs = GeneratedColumn<int>(
    'played_at_ms',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _durationMsMeta = const VerificationMeta(
    'durationMs',
  );
  @override
  late final GeneratedColumn<int> durationMs = GeneratedColumn<int>(
    'duration_ms',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _payloadJsonMeta = const VerificationMeta(
    'payloadJson',
  );
  @override
  late final GeneratedColumn<String> payloadJson = GeneratedColumn<String>(
    'payload_json',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    trackId,
    sourceId,
    playedAtMs,
    durationMs,
    payloadJson,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'scrobble_outbox';
  @override
  VerificationContext validateIntegrity(
    Insertable<ScrobbleRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('track_id')) {
      context.handle(
        _trackIdMeta,
        trackId.isAcceptableOrUnknown(data['track_id']!, _trackIdMeta),
      );
    } else if (isInserting) {
      context.missing(_trackIdMeta);
    }
    if (data.containsKey('source_id')) {
      context.handle(
        _sourceIdMeta,
        sourceId.isAcceptableOrUnknown(data['source_id']!, _sourceIdMeta),
      );
    } else if (isInserting) {
      context.missing(_sourceIdMeta);
    }
    if (data.containsKey('played_at_ms')) {
      context.handle(
        _playedAtMsMeta,
        playedAtMs.isAcceptableOrUnknown(
          data['played_at_ms']!,
          _playedAtMsMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_playedAtMsMeta);
    }
    if (data.containsKey('duration_ms')) {
      context.handle(
        _durationMsMeta,
        durationMs.isAcceptableOrUnknown(data['duration_ms']!, _durationMsMeta),
      );
    }
    if (data.containsKey('payload_json')) {
      context.handle(
        _payloadJsonMeta,
        payloadJson.isAcceptableOrUnknown(
          data['payload_json']!,
          _payloadJsonMeta,
        ),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  ScrobbleRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return ScrobbleRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      trackId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}track_id'],
      )!,
      sourceId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}source_id'],
      )!,
      playedAtMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}played_at_ms'],
      )!,
      durationMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}duration_ms'],
      )!,
      payloadJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}payload_json'],
      ),
    );
  }

  @override
  $ScrobbleOutboxTable createAlias(String alias) {
    return $ScrobbleOutboxTable(attachedDatabase, alias);
  }
}

class ScrobbleRow extends DataClass implements Insertable<ScrobbleRow> {
  final int id;
  final String trackId;
  final String sourceId;
  final int playedAtMs;
  final int durationMs;
  final String? payloadJson;
  const ScrobbleRow({
    required this.id,
    required this.trackId,
    required this.sourceId,
    required this.playedAtMs,
    required this.durationMs,
    this.payloadJson,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['track_id'] = Variable<String>(trackId);
    map['source_id'] = Variable<String>(sourceId);
    map['played_at_ms'] = Variable<int>(playedAtMs);
    map['duration_ms'] = Variable<int>(durationMs);
    if (!nullToAbsent || payloadJson != null) {
      map['payload_json'] = Variable<String>(payloadJson);
    }
    return map;
  }

  ScrobbleOutboxCompanion toCompanion(bool nullToAbsent) {
    return ScrobbleOutboxCompanion(
      id: Value(id),
      trackId: Value(trackId),
      sourceId: Value(sourceId),
      playedAtMs: Value(playedAtMs),
      durationMs: Value(durationMs),
      payloadJson: payloadJson == null && nullToAbsent
          ? const Value.absent()
          : Value(payloadJson),
    );
  }

  factory ScrobbleRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return ScrobbleRow(
      id: serializer.fromJson<int>(json['id']),
      trackId: serializer.fromJson<String>(json['trackId']),
      sourceId: serializer.fromJson<String>(json['sourceId']),
      playedAtMs: serializer.fromJson<int>(json['playedAtMs']),
      durationMs: serializer.fromJson<int>(json['durationMs']),
      payloadJson: serializer.fromJson<String?>(json['payloadJson']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'trackId': serializer.toJson<String>(trackId),
      'sourceId': serializer.toJson<String>(sourceId),
      'playedAtMs': serializer.toJson<int>(playedAtMs),
      'durationMs': serializer.toJson<int>(durationMs),
      'payloadJson': serializer.toJson<String?>(payloadJson),
    };
  }

  ScrobbleRow copyWith({
    int? id,
    String? trackId,
    String? sourceId,
    int? playedAtMs,
    int? durationMs,
    Value<String?> payloadJson = const Value.absent(),
  }) => ScrobbleRow(
    id: id ?? this.id,
    trackId: trackId ?? this.trackId,
    sourceId: sourceId ?? this.sourceId,
    playedAtMs: playedAtMs ?? this.playedAtMs,
    durationMs: durationMs ?? this.durationMs,
    payloadJson: payloadJson.present ? payloadJson.value : this.payloadJson,
  );
  ScrobbleRow copyWithCompanion(ScrobbleOutboxCompanion data) {
    return ScrobbleRow(
      id: data.id.present ? data.id.value : this.id,
      trackId: data.trackId.present ? data.trackId.value : this.trackId,
      sourceId: data.sourceId.present ? data.sourceId.value : this.sourceId,
      playedAtMs: data.playedAtMs.present
          ? data.playedAtMs.value
          : this.playedAtMs,
      durationMs: data.durationMs.present
          ? data.durationMs.value
          : this.durationMs,
      payloadJson: data.payloadJson.present
          ? data.payloadJson.value
          : this.payloadJson,
    );
  }

  @override
  String toString() {
    return (StringBuffer('ScrobbleRow(')
          ..write('id: $id, ')
          ..write('trackId: $trackId, ')
          ..write('sourceId: $sourceId, ')
          ..write('playedAtMs: $playedAtMs, ')
          ..write('durationMs: $durationMs, ')
          ..write('payloadJson: $payloadJson')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(id, trackId, sourceId, playedAtMs, durationMs, payloadJson);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is ScrobbleRow &&
          other.id == this.id &&
          other.trackId == this.trackId &&
          other.sourceId == this.sourceId &&
          other.playedAtMs == this.playedAtMs &&
          other.durationMs == this.durationMs &&
          other.payloadJson == this.payloadJson);
}

class ScrobbleOutboxCompanion extends UpdateCompanion<ScrobbleRow> {
  final Value<int> id;
  final Value<String> trackId;
  final Value<String> sourceId;
  final Value<int> playedAtMs;
  final Value<int> durationMs;
  final Value<String?> payloadJson;
  const ScrobbleOutboxCompanion({
    this.id = const Value.absent(),
    this.trackId = const Value.absent(),
    this.sourceId = const Value.absent(),
    this.playedAtMs = const Value.absent(),
    this.durationMs = const Value.absent(),
    this.payloadJson = const Value.absent(),
  });
  ScrobbleOutboxCompanion.insert({
    this.id = const Value.absent(),
    required String trackId,
    required String sourceId,
    required int playedAtMs,
    this.durationMs = const Value.absent(),
    this.payloadJson = const Value.absent(),
  }) : trackId = Value(trackId),
       sourceId = Value(sourceId),
       playedAtMs = Value(playedAtMs);
  static Insertable<ScrobbleRow> custom({
    Expression<int>? id,
    Expression<String>? trackId,
    Expression<String>? sourceId,
    Expression<int>? playedAtMs,
    Expression<int>? durationMs,
    Expression<String>? payloadJson,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (trackId != null) 'track_id': trackId,
      if (sourceId != null) 'source_id': sourceId,
      if (playedAtMs != null) 'played_at_ms': playedAtMs,
      if (durationMs != null) 'duration_ms': durationMs,
      if (payloadJson != null) 'payload_json': payloadJson,
    });
  }

  ScrobbleOutboxCompanion copyWith({
    Value<int>? id,
    Value<String>? trackId,
    Value<String>? sourceId,
    Value<int>? playedAtMs,
    Value<int>? durationMs,
    Value<String?>? payloadJson,
  }) {
    return ScrobbleOutboxCompanion(
      id: id ?? this.id,
      trackId: trackId ?? this.trackId,
      sourceId: sourceId ?? this.sourceId,
      playedAtMs: playedAtMs ?? this.playedAtMs,
      durationMs: durationMs ?? this.durationMs,
      payloadJson: payloadJson ?? this.payloadJson,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (trackId.present) {
      map['track_id'] = Variable<String>(trackId.value);
    }
    if (sourceId.present) {
      map['source_id'] = Variable<String>(sourceId.value);
    }
    if (playedAtMs.present) {
      map['played_at_ms'] = Variable<int>(playedAtMs.value);
    }
    if (durationMs.present) {
      map['duration_ms'] = Variable<int>(durationMs.value);
    }
    if (payloadJson.present) {
      map['payload_json'] = Variable<String>(payloadJson.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('ScrobbleOutboxCompanion(')
          ..write('id: $id, ')
          ..write('trackId: $trackId, ')
          ..write('sourceId: $sourceId, ')
          ..write('playedAtMs: $playedAtMs, ')
          ..write('durationMs: $durationMs, ')
          ..write('payloadJson: $payloadJson')
          ..write(')'))
        .toString();
  }
}

class $TrackEmbeddingsTable extends TrackEmbeddings
    with TableInfo<$TrackEmbeddingsTable, TrackEmbeddingRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $TrackEmbeddingsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _trackIdMeta = const VerificationMeta(
    'trackId',
  );
  @override
  late final GeneratedColumn<String> trackId = GeneratedColumn<String>(
    'track_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _vectorBlobMeta = const VerificationMeta(
    'vectorBlob',
  );
  @override
  late final GeneratedColumn<Uint8List> vectorBlob = GeneratedColumn<Uint8List>(
    'vector_blob',
    aliasedName,
    false,
    type: DriftSqlType.blob,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _modelVersionMeta = const VerificationMeta(
    'modelVersion',
  );
  @override
  late final GeneratedColumn<String> modelVersion = GeneratedColumn<String>(
    'model_version',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _extractedAtMsMeta = const VerificationMeta(
    'extractedAtMs',
  );
  @override
  late final GeneratedColumn<int> extractedAtMs = GeneratedColumn<int>(
    'extracted_at_ms',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    trackId,
    vectorBlob,
    modelVersion,
    extractedAtMs,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'track_embeddings';
  @override
  VerificationContext validateIntegrity(
    Insertable<TrackEmbeddingRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('track_id')) {
      context.handle(
        _trackIdMeta,
        trackId.isAcceptableOrUnknown(data['track_id']!, _trackIdMeta),
      );
    } else if (isInserting) {
      context.missing(_trackIdMeta);
    }
    if (data.containsKey('vector_blob')) {
      context.handle(
        _vectorBlobMeta,
        vectorBlob.isAcceptableOrUnknown(data['vector_blob']!, _vectorBlobMeta),
      );
    } else if (isInserting) {
      context.missing(_vectorBlobMeta);
    }
    if (data.containsKey('model_version')) {
      context.handle(
        _modelVersionMeta,
        modelVersion.isAcceptableOrUnknown(
          data['model_version']!,
          _modelVersionMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_modelVersionMeta);
    }
    if (data.containsKey('extracted_at_ms')) {
      context.handle(
        _extractedAtMsMeta,
        extractedAtMs.isAcceptableOrUnknown(
          data['extracted_at_ms']!,
          _extractedAtMsMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_extractedAtMsMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {trackId};
  @override
  TrackEmbeddingRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return TrackEmbeddingRow(
      trackId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}track_id'],
      )!,
      vectorBlob: attachedDatabase.typeMapping.read(
        DriftSqlType.blob,
        data['${effectivePrefix}vector_blob'],
      )!,
      modelVersion: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}model_version'],
      )!,
      extractedAtMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}extracted_at_ms'],
      )!,
    );
  }

  @override
  $TrackEmbeddingsTable createAlias(String alias) {
    return $TrackEmbeddingsTable(attachedDatabase, alias);
  }
}

class TrackEmbeddingRow extends DataClass
    implements Insertable<TrackEmbeddingRow> {
  final String trackId;
  final Uint8List vectorBlob;
  final String modelVersion;
  final int extractedAtMs;
  const TrackEmbeddingRow({
    required this.trackId,
    required this.vectorBlob,
    required this.modelVersion,
    required this.extractedAtMs,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['track_id'] = Variable<String>(trackId);
    map['vector_blob'] = Variable<Uint8List>(vectorBlob);
    map['model_version'] = Variable<String>(modelVersion);
    map['extracted_at_ms'] = Variable<int>(extractedAtMs);
    return map;
  }

  TrackEmbeddingsCompanion toCompanion(bool nullToAbsent) {
    return TrackEmbeddingsCompanion(
      trackId: Value(trackId),
      vectorBlob: Value(vectorBlob),
      modelVersion: Value(modelVersion),
      extractedAtMs: Value(extractedAtMs),
    );
  }

  factory TrackEmbeddingRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return TrackEmbeddingRow(
      trackId: serializer.fromJson<String>(json['trackId']),
      vectorBlob: serializer.fromJson<Uint8List>(json['vectorBlob']),
      modelVersion: serializer.fromJson<String>(json['modelVersion']),
      extractedAtMs: serializer.fromJson<int>(json['extractedAtMs']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'trackId': serializer.toJson<String>(trackId),
      'vectorBlob': serializer.toJson<Uint8List>(vectorBlob),
      'modelVersion': serializer.toJson<String>(modelVersion),
      'extractedAtMs': serializer.toJson<int>(extractedAtMs),
    };
  }

  TrackEmbeddingRow copyWith({
    String? trackId,
    Uint8List? vectorBlob,
    String? modelVersion,
    int? extractedAtMs,
  }) => TrackEmbeddingRow(
    trackId: trackId ?? this.trackId,
    vectorBlob: vectorBlob ?? this.vectorBlob,
    modelVersion: modelVersion ?? this.modelVersion,
    extractedAtMs: extractedAtMs ?? this.extractedAtMs,
  );
  TrackEmbeddingRow copyWithCompanion(TrackEmbeddingsCompanion data) {
    return TrackEmbeddingRow(
      trackId: data.trackId.present ? data.trackId.value : this.trackId,
      vectorBlob: data.vectorBlob.present
          ? data.vectorBlob.value
          : this.vectorBlob,
      modelVersion: data.modelVersion.present
          ? data.modelVersion.value
          : this.modelVersion,
      extractedAtMs: data.extractedAtMs.present
          ? data.extractedAtMs.value
          : this.extractedAtMs,
    );
  }

  @override
  String toString() {
    return (StringBuffer('TrackEmbeddingRow(')
          ..write('trackId: $trackId, ')
          ..write('vectorBlob: $vectorBlob, ')
          ..write('modelVersion: $modelVersion, ')
          ..write('extractedAtMs: $extractedAtMs')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    trackId,
    $driftBlobEquality.hash(vectorBlob),
    modelVersion,
    extractedAtMs,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is TrackEmbeddingRow &&
          other.trackId == this.trackId &&
          $driftBlobEquality.equals(other.vectorBlob, this.vectorBlob) &&
          other.modelVersion == this.modelVersion &&
          other.extractedAtMs == this.extractedAtMs);
}

class TrackEmbeddingsCompanion extends UpdateCompanion<TrackEmbeddingRow> {
  final Value<String> trackId;
  final Value<Uint8List> vectorBlob;
  final Value<String> modelVersion;
  final Value<int> extractedAtMs;
  final Value<int> rowid;
  const TrackEmbeddingsCompanion({
    this.trackId = const Value.absent(),
    this.vectorBlob = const Value.absent(),
    this.modelVersion = const Value.absent(),
    this.extractedAtMs = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  TrackEmbeddingsCompanion.insert({
    required String trackId,
    required Uint8List vectorBlob,
    required String modelVersion,
    required int extractedAtMs,
    this.rowid = const Value.absent(),
  }) : trackId = Value(trackId),
       vectorBlob = Value(vectorBlob),
       modelVersion = Value(modelVersion),
       extractedAtMs = Value(extractedAtMs);
  static Insertable<TrackEmbeddingRow> custom({
    Expression<String>? trackId,
    Expression<Uint8List>? vectorBlob,
    Expression<String>? modelVersion,
    Expression<int>? extractedAtMs,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (trackId != null) 'track_id': trackId,
      if (vectorBlob != null) 'vector_blob': vectorBlob,
      if (modelVersion != null) 'model_version': modelVersion,
      if (extractedAtMs != null) 'extracted_at_ms': extractedAtMs,
      if (rowid != null) 'rowid': rowid,
    });
  }

  TrackEmbeddingsCompanion copyWith({
    Value<String>? trackId,
    Value<Uint8List>? vectorBlob,
    Value<String>? modelVersion,
    Value<int>? extractedAtMs,
    Value<int>? rowid,
  }) {
    return TrackEmbeddingsCompanion(
      trackId: trackId ?? this.trackId,
      vectorBlob: vectorBlob ?? this.vectorBlob,
      modelVersion: modelVersion ?? this.modelVersion,
      extractedAtMs: extractedAtMs ?? this.extractedAtMs,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (trackId.present) {
      map['track_id'] = Variable<String>(trackId.value);
    }
    if (vectorBlob.present) {
      map['vector_blob'] = Variable<Uint8List>(vectorBlob.value);
    }
    if (modelVersion.present) {
      map['model_version'] = Variable<String>(modelVersion.value);
    }
    if (extractedAtMs.present) {
      map['extracted_at_ms'] = Variable<int>(extractedAtMs.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('TrackEmbeddingsCompanion(')
          ..write('trackId: $trackId, ')
          ..write('vectorBlob: $vectorBlob, ')
          ..write('modelVersion: $modelVersion, ')
          ..write('extractedAtMs: $extractedAtMs, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $PlaylistsTable extends Playlists
    with TableInfo<$PlaylistsTable, PlaylistRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $PlaylistsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _nameMeta = const VerificationMeta('name');
  @override
  late final GeneratedColumn<String> name = GeneratedColumn<String>(
    'name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _createdAtMsMeta = const VerificationMeta(
    'createdAtMs',
  );
  @override
  late final GeneratedColumn<int> createdAtMs = GeneratedColumn<int>(
    'created_at_ms',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _updatedAtMsMeta = const VerificationMeta(
    'updatedAtMs',
  );
  @override
  late final GeneratedColumn<int> updatedAtMs = GeneratedColumn<int>(
    'updated_at_ms',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [id, name, createdAtMs, updatedAtMs];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'playlists';
  @override
  VerificationContext validateIntegrity(
    Insertable<PlaylistRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('name')) {
      context.handle(
        _nameMeta,
        name.isAcceptableOrUnknown(data['name']!, _nameMeta),
      );
    } else if (isInserting) {
      context.missing(_nameMeta);
    }
    if (data.containsKey('created_at_ms')) {
      context.handle(
        _createdAtMsMeta,
        createdAtMs.isAcceptableOrUnknown(
          data['created_at_ms']!,
          _createdAtMsMeta,
        ),
      );
    }
    if (data.containsKey('updated_at_ms')) {
      context.handle(
        _updatedAtMsMeta,
        updatedAtMs.isAcceptableOrUnknown(
          data['updated_at_ms']!,
          _updatedAtMsMeta,
        ),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  PlaylistRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return PlaylistRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      )!,
      createdAtMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}created_at_ms'],
      ),
      updatedAtMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}updated_at_ms'],
      ),
    );
  }

  @override
  $PlaylistsTable createAlias(String alias) {
    return $PlaylistsTable(attachedDatabase, alias);
  }
}

class PlaylistRow extends DataClass implements Insertable<PlaylistRow> {
  final String id;
  final String name;
  final int? createdAtMs;
  final int? updatedAtMs;
  const PlaylistRow({
    required this.id,
    required this.name,
    this.createdAtMs,
    this.updatedAtMs,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['name'] = Variable<String>(name);
    if (!nullToAbsent || createdAtMs != null) {
      map['created_at_ms'] = Variable<int>(createdAtMs);
    }
    if (!nullToAbsent || updatedAtMs != null) {
      map['updated_at_ms'] = Variable<int>(updatedAtMs);
    }
    return map;
  }

  PlaylistsCompanion toCompanion(bool nullToAbsent) {
    return PlaylistsCompanion(
      id: Value(id),
      name: Value(name),
      createdAtMs: createdAtMs == null && nullToAbsent
          ? const Value.absent()
          : Value(createdAtMs),
      updatedAtMs: updatedAtMs == null && nullToAbsent
          ? const Value.absent()
          : Value(updatedAtMs),
    );
  }

  factory PlaylistRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return PlaylistRow(
      id: serializer.fromJson<String>(json['id']),
      name: serializer.fromJson<String>(json['name']),
      createdAtMs: serializer.fromJson<int?>(json['createdAtMs']),
      updatedAtMs: serializer.fromJson<int?>(json['updatedAtMs']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'name': serializer.toJson<String>(name),
      'createdAtMs': serializer.toJson<int?>(createdAtMs),
      'updatedAtMs': serializer.toJson<int?>(updatedAtMs),
    };
  }

  PlaylistRow copyWith({
    String? id,
    String? name,
    Value<int?> createdAtMs = const Value.absent(),
    Value<int?> updatedAtMs = const Value.absent(),
  }) => PlaylistRow(
    id: id ?? this.id,
    name: name ?? this.name,
    createdAtMs: createdAtMs.present ? createdAtMs.value : this.createdAtMs,
    updatedAtMs: updatedAtMs.present ? updatedAtMs.value : this.updatedAtMs,
  );
  PlaylistRow copyWithCompanion(PlaylistsCompanion data) {
    return PlaylistRow(
      id: data.id.present ? data.id.value : this.id,
      name: data.name.present ? data.name.value : this.name,
      createdAtMs: data.createdAtMs.present
          ? data.createdAtMs.value
          : this.createdAtMs,
      updatedAtMs: data.updatedAtMs.present
          ? data.updatedAtMs.value
          : this.updatedAtMs,
    );
  }

  @override
  String toString() {
    return (StringBuffer('PlaylistRow(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('createdAtMs: $createdAtMs, ')
          ..write('updatedAtMs: $updatedAtMs')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, name, createdAtMs, updatedAtMs);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is PlaylistRow &&
          other.id == this.id &&
          other.name == this.name &&
          other.createdAtMs == this.createdAtMs &&
          other.updatedAtMs == this.updatedAtMs);
}

class PlaylistsCompanion extends UpdateCompanion<PlaylistRow> {
  final Value<String> id;
  final Value<String> name;
  final Value<int?> createdAtMs;
  final Value<int?> updatedAtMs;
  final Value<int> rowid;
  const PlaylistsCompanion({
    this.id = const Value.absent(),
    this.name = const Value.absent(),
    this.createdAtMs = const Value.absent(),
    this.updatedAtMs = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  PlaylistsCompanion.insert({
    required String id,
    required String name,
    this.createdAtMs = const Value.absent(),
    this.updatedAtMs = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       name = Value(name);
  static Insertable<PlaylistRow> custom({
    Expression<String>? id,
    Expression<String>? name,
    Expression<int>? createdAtMs,
    Expression<int>? updatedAtMs,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (name != null) 'name': name,
      if (createdAtMs != null) 'created_at_ms': createdAtMs,
      if (updatedAtMs != null) 'updated_at_ms': updatedAtMs,
      if (rowid != null) 'rowid': rowid,
    });
  }

  PlaylistsCompanion copyWith({
    Value<String>? id,
    Value<String>? name,
    Value<int?>? createdAtMs,
    Value<int?>? updatedAtMs,
    Value<int>? rowid,
  }) {
    return PlaylistsCompanion(
      id: id ?? this.id,
      name: name ?? this.name,
      createdAtMs: createdAtMs ?? this.createdAtMs,
      updatedAtMs: updatedAtMs ?? this.updatedAtMs,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (createdAtMs.present) {
      map['created_at_ms'] = Variable<int>(createdAtMs.value);
    }
    if (updatedAtMs.present) {
      map['updated_at_ms'] = Variable<int>(updatedAtMs.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('PlaylistsCompanion(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('createdAtMs: $createdAtMs, ')
          ..write('updatedAtMs: $updatedAtMs, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $PlaylistEntriesTable extends PlaylistEntries
    with TableInfo<$PlaylistEntriesTable, PlaylistEntryRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $PlaylistEntriesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _playlistIdMeta = const VerificationMeta(
    'playlistId',
  );
  @override
  late final GeneratedColumn<String> playlistId = GeneratedColumn<String>(
    'playlist_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    $customConstraints: 'NOT NULL REFERENCES playlists (id) ON DELETE CASCADE',
  );
  static const VerificationMeta _trackIdMeta = const VerificationMeta(
    'trackId',
  );
  @override
  late final GeneratedColumn<String> trackId = GeneratedColumn<String>(
    'track_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _positionIndexMeta = const VerificationMeta(
    'positionIndex',
  );
  @override
  late final GeneratedColumn<int> positionIndex = GeneratedColumn<int>(
    'position_index',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [playlistId, trackId, positionIndex];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'playlist_entries';
  @override
  VerificationContext validateIntegrity(
    Insertable<PlaylistEntryRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('playlist_id')) {
      context.handle(
        _playlistIdMeta,
        playlistId.isAcceptableOrUnknown(data['playlist_id']!, _playlistIdMeta),
      );
    } else if (isInserting) {
      context.missing(_playlistIdMeta);
    }
    if (data.containsKey('track_id')) {
      context.handle(
        _trackIdMeta,
        trackId.isAcceptableOrUnknown(data['track_id']!, _trackIdMeta),
      );
    } else if (isInserting) {
      context.missing(_trackIdMeta);
    }
    if (data.containsKey('position_index')) {
      context.handle(
        _positionIndexMeta,
        positionIndex.isAcceptableOrUnknown(
          data['position_index']!,
          _positionIndexMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_positionIndexMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {playlistId, positionIndex};
  @override
  PlaylistEntryRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return PlaylistEntryRow(
      playlistId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}playlist_id'],
      )!,
      trackId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}track_id'],
      )!,
      positionIndex: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}position_index'],
      )!,
    );
  }

  @override
  $PlaylistEntriesTable createAlias(String alias) {
    return $PlaylistEntriesTable(attachedDatabase, alias);
  }
}

class PlaylistEntryRow extends DataClass
    implements Insertable<PlaylistEntryRow> {
  final String playlistId;
  final String trackId;
  final int positionIndex;
  const PlaylistEntryRow({
    required this.playlistId,
    required this.trackId,
    required this.positionIndex,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['playlist_id'] = Variable<String>(playlistId);
    map['track_id'] = Variable<String>(trackId);
    map['position_index'] = Variable<int>(positionIndex);
    return map;
  }

  PlaylistEntriesCompanion toCompanion(bool nullToAbsent) {
    return PlaylistEntriesCompanion(
      playlistId: Value(playlistId),
      trackId: Value(trackId),
      positionIndex: Value(positionIndex),
    );
  }

  factory PlaylistEntryRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return PlaylistEntryRow(
      playlistId: serializer.fromJson<String>(json['playlistId']),
      trackId: serializer.fromJson<String>(json['trackId']),
      positionIndex: serializer.fromJson<int>(json['positionIndex']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'playlistId': serializer.toJson<String>(playlistId),
      'trackId': serializer.toJson<String>(trackId),
      'positionIndex': serializer.toJson<int>(positionIndex),
    };
  }

  PlaylistEntryRow copyWith({
    String? playlistId,
    String? trackId,
    int? positionIndex,
  }) => PlaylistEntryRow(
    playlistId: playlistId ?? this.playlistId,
    trackId: trackId ?? this.trackId,
    positionIndex: positionIndex ?? this.positionIndex,
  );
  PlaylistEntryRow copyWithCompanion(PlaylistEntriesCompanion data) {
    return PlaylistEntryRow(
      playlistId: data.playlistId.present
          ? data.playlistId.value
          : this.playlistId,
      trackId: data.trackId.present ? data.trackId.value : this.trackId,
      positionIndex: data.positionIndex.present
          ? data.positionIndex.value
          : this.positionIndex,
    );
  }

  @override
  String toString() {
    return (StringBuffer('PlaylistEntryRow(')
          ..write('playlistId: $playlistId, ')
          ..write('trackId: $trackId, ')
          ..write('positionIndex: $positionIndex')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(playlistId, trackId, positionIndex);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is PlaylistEntryRow &&
          other.playlistId == this.playlistId &&
          other.trackId == this.trackId &&
          other.positionIndex == this.positionIndex);
}

class PlaylistEntriesCompanion extends UpdateCompanion<PlaylistEntryRow> {
  final Value<String> playlistId;
  final Value<String> trackId;
  final Value<int> positionIndex;
  final Value<int> rowid;
  const PlaylistEntriesCompanion({
    this.playlistId = const Value.absent(),
    this.trackId = const Value.absent(),
    this.positionIndex = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  PlaylistEntriesCompanion.insert({
    required String playlistId,
    required String trackId,
    required int positionIndex,
    this.rowid = const Value.absent(),
  }) : playlistId = Value(playlistId),
       trackId = Value(trackId),
       positionIndex = Value(positionIndex);
  static Insertable<PlaylistEntryRow> custom({
    Expression<String>? playlistId,
    Expression<String>? trackId,
    Expression<int>? positionIndex,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (playlistId != null) 'playlist_id': playlistId,
      if (trackId != null) 'track_id': trackId,
      if (positionIndex != null) 'position_index': positionIndex,
      if (rowid != null) 'rowid': rowid,
    });
  }

  PlaylistEntriesCompanion copyWith({
    Value<String>? playlistId,
    Value<String>? trackId,
    Value<int>? positionIndex,
    Value<int>? rowid,
  }) {
    return PlaylistEntriesCompanion(
      playlistId: playlistId ?? this.playlistId,
      trackId: trackId ?? this.trackId,
      positionIndex: positionIndex ?? this.positionIndex,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (playlistId.present) {
      map['playlist_id'] = Variable<String>(playlistId.value);
    }
    if (trackId.present) {
      map['track_id'] = Variable<String>(trackId.value);
    }
    if (positionIndex.present) {
      map['position_index'] = Variable<int>(positionIndex.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('PlaylistEntriesCompanion(')
          ..write('playlistId: $playlistId, ')
          ..write('trackId: $trackId, ')
          ..write('positionIndex: $positionIndex, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $InteractionEventsTable extends InteractionEvents
    with TableInfo<$InteractionEventsTable, InteractionEventRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $InteractionEventsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
    'id',
    aliasedName,
    false,
    hasAutoIncrement: true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'PRIMARY KEY AUTOINCREMENT',
    ),
  );
  static const VerificationMeta _trackIdMeta = const VerificationMeta(
    'trackId',
  );
  @override
  late final GeneratedColumn<String> trackId = GeneratedColumn<String>(
    'track_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _eventTypeMeta = const VerificationMeta(
    'eventType',
  );
  @override
  late final GeneratedColumn<String> eventType = GeneratedColumn<String>(
    'event_type',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _rewardMeta = const VerificationMeta('reward');
  @override
  late final GeneratedColumn<double> reward = GeneratedColumn<double>(
    'reward',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _hourOfDayMeta = const VerificationMeta(
    'hourOfDay',
  );
  @override
  late final GeneratedColumn<int> hourOfDay = GeneratedColumn<int>(
    'hour_of_day',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _dayOfWeekMeta = const VerificationMeta(
    'dayOfWeek',
  );
  @override
  late final GeneratedColumn<int> dayOfWeek = GeneratedColumn<int>(
    'day_of_week',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _moodContextMeta = const VerificationMeta(
    'moodContext',
  );
  @override
  late final GeneratedColumn<String> moodContext = GeneratedColumn<String>(
    'mood_context',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _createdAtMsMeta = const VerificationMeta(
    'createdAtMs',
  );
  @override
  late final GeneratedColumn<int> createdAtMs = GeneratedColumn<int>(
    'created_at_ms',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    trackId,
    eventType,
    reward,
    hourOfDay,
    dayOfWeek,
    moodContext,
    createdAtMs,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'interaction_events';
  @override
  VerificationContext validateIntegrity(
    Insertable<InteractionEventRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('track_id')) {
      context.handle(
        _trackIdMeta,
        trackId.isAcceptableOrUnknown(data['track_id']!, _trackIdMeta),
      );
    } else if (isInserting) {
      context.missing(_trackIdMeta);
    }
    if (data.containsKey('event_type')) {
      context.handle(
        _eventTypeMeta,
        eventType.isAcceptableOrUnknown(data['event_type']!, _eventTypeMeta),
      );
    } else if (isInserting) {
      context.missing(_eventTypeMeta);
    }
    if (data.containsKey('reward')) {
      context.handle(
        _rewardMeta,
        reward.isAcceptableOrUnknown(data['reward']!, _rewardMeta),
      );
    } else if (isInserting) {
      context.missing(_rewardMeta);
    }
    if (data.containsKey('hour_of_day')) {
      context.handle(
        _hourOfDayMeta,
        hourOfDay.isAcceptableOrUnknown(data['hour_of_day']!, _hourOfDayMeta),
      );
    } else if (isInserting) {
      context.missing(_hourOfDayMeta);
    }
    if (data.containsKey('day_of_week')) {
      context.handle(
        _dayOfWeekMeta,
        dayOfWeek.isAcceptableOrUnknown(data['day_of_week']!, _dayOfWeekMeta),
      );
    } else if (isInserting) {
      context.missing(_dayOfWeekMeta);
    }
    if (data.containsKey('mood_context')) {
      context.handle(
        _moodContextMeta,
        moodContext.isAcceptableOrUnknown(
          data['mood_context']!,
          _moodContextMeta,
        ),
      );
    }
    if (data.containsKey('created_at_ms')) {
      context.handle(
        _createdAtMsMeta,
        createdAtMs.isAcceptableOrUnknown(
          data['created_at_ms']!,
          _createdAtMsMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_createdAtMsMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  InteractionEventRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return InteractionEventRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      trackId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}track_id'],
      )!,
      eventType: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}event_type'],
      )!,
      reward: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}reward'],
      )!,
      hourOfDay: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}hour_of_day'],
      )!,
      dayOfWeek: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}day_of_week'],
      )!,
      moodContext: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}mood_context'],
      ),
      createdAtMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}created_at_ms'],
      )!,
    );
  }

  @override
  $InteractionEventsTable createAlias(String alias) {
    return $InteractionEventsTable(attachedDatabase, alias);
  }
}

class InteractionEventRow extends DataClass
    implements Insertable<InteractionEventRow> {
  final int id;
  final String trackId;
  final String eventType;
  final double reward;
  final int hourOfDay;
  final int dayOfWeek;
  final String? moodContext;
  final int createdAtMs;
  const InteractionEventRow({
    required this.id,
    required this.trackId,
    required this.eventType,
    required this.reward,
    required this.hourOfDay,
    required this.dayOfWeek,
    this.moodContext,
    required this.createdAtMs,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['track_id'] = Variable<String>(trackId);
    map['event_type'] = Variable<String>(eventType);
    map['reward'] = Variable<double>(reward);
    map['hour_of_day'] = Variable<int>(hourOfDay);
    map['day_of_week'] = Variable<int>(dayOfWeek);
    if (!nullToAbsent || moodContext != null) {
      map['mood_context'] = Variable<String>(moodContext);
    }
    map['created_at_ms'] = Variable<int>(createdAtMs);
    return map;
  }

  InteractionEventsCompanion toCompanion(bool nullToAbsent) {
    return InteractionEventsCompanion(
      id: Value(id),
      trackId: Value(trackId),
      eventType: Value(eventType),
      reward: Value(reward),
      hourOfDay: Value(hourOfDay),
      dayOfWeek: Value(dayOfWeek),
      moodContext: moodContext == null && nullToAbsent
          ? const Value.absent()
          : Value(moodContext),
      createdAtMs: Value(createdAtMs),
    );
  }

  factory InteractionEventRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return InteractionEventRow(
      id: serializer.fromJson<int>(json['id']),
      trackId: serializer.fromJson<String>(json['trackId']),
      eventType: serializer.fromJson<String>(json['eventType']),
      reward: serializer.fromJson<double>(json['reward']),
      hourOfDay: serializer.fromJson<int>(json['hourOfDay']),
      dayOfWeek: serializer.fromJson<int>(json['dayOfWeek']),
      moodContext: serializer.fromJson<String?>(json['moodContext']),
      createdAtMs: serializer.fromJson<int>(json['createdAtMs']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'trackId': serializer.toJson<String>(trackId),
      'eventType': serializer.toJson<String>(eventType),
      'reward': serializer.toJson<double>(reward),
      'hourOfDay': serializer.toJson<int>(hourOfDay),
      'dayOfWeek': serializer.toJson<int>(dayOfWeek),
      'moodContext': serializer.toJson<String?>(moodContext),
      'createdAtMs': serializer.toJson<int>(createdAtMs),
    };
  }

  InteractionEventRow copyWith({
    int? id,
    String? trackId,
    String? eventType,
    double? reward,
    int? hourOfDay,
    int? dayOfWeek,
    Value<String?> moodContext = const Value.absent(),
    int? createdAtMs,
  }) => InteractionEventRow(
    id: id ?? this.id,
    trackId: trackId ?? this.trackId,
    eventType: eventType ?? this.eventType,
    reward: reward ?? this.reward,
    hourOfDay: hourOfDay ?? this.hourOfDay,
    dayOfWeek: dayOfWeek ?? this.dayOfWeek,
    moodContext: moodContext.present ? moodContext.value : this.moodContext,
    createdAtMs: createdAtMs ?? this.createdAtMs,
  );
  InteractionEventRow copyWithCompanion(InteractionEventsCompanion data) {
    return InteractionEventRow(
      id: data.id.present ? data.id.value : this.id,
      trackId: data.trackId.present ? data.trackId.value : this.trackId,
      eventType: data.eventType.present ? data.eventType.value : this.eventType,
      reward: data.reward.present ? data.reward.value : this.reward,
      hourOfDay: data.hourOfDay.present ? data.hourOfDay.value : this.hourOfDay,
      dayOfWeek: data.dayOfWeek.present ? data.dayOfWeek.value : this.dayOfWeek,
      moodContext: data.moodContext.present
          ? data.moodContext.value
          : this.moodContext,
      createdAtMs: data.createdAtMs.present
          ? data.createdAtMs.value
          : this.createdAtMs,
    );
  }

  @override
  String toString() {
    return (StringBuffer('InteractionEventRow(')
          ..write('id: $id, ')
          ..write('trackId: $trackId, ')
          ..write('eventType: $eventType, ')
          ..write('reward: $reward, ')
          ..write('hourOfDay: $hourOfDay, ')
          ..write('dayOfWeek: $dayOfWeek, ')
          ..write('moodContext: $moodContext, ')
          ..write('createdAtMs: $createdAtMs')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    trackId,
    eventType,
    reward,
    hourOfDay,
    dayOfWeek,
    moodContext,
    createdAtMs,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is InteractionEventRow &&
          other.id == this.id &&
          other.trackId == this.trackId &&
          other.eventType == this.eventType &&
          other.reward == this.reward &&
          other.hourOfDay == this.hourOfDay &&
          other.dayOfWeek == this.dayOfWeek &&
          other.moodContext == this.moodContext &&
          other.createdAtMs == this.createdAtMs);
}

class InteractionEventsCompanion extends UpdateCompanion<InteractionEventRow> {
  final Value<int> id;
  final Value<String> trackId;
  final Value<String> eventType;
  final Value<double> reward;
  final Value<int> hourOfDay;
  final Value<int> dayOfWeek;
  final Value<String?> moodContext;
  final Value<int> createdAtMs;
  const InteractionEventsCompanion({
    this.id = const Value.absent(),
    this.trackId = const Value.absent(),
    this.eventType = const Value.absent(),
    this.reward = const Value.absent(),
    this.hourOfDay = const Value.absent(),
    this.dayOfWeek = const Value.absent(),
    this.moodContext = const Value.absent(),
    this.createdAtMs = const Value.absent(),
  });
  InteractionEventsCompanion.insert({
    this.id = const Value.absent(),
    required String trackId,
    required String eventType,
    required double reward,
    required int hourOfDay,
    required int dayOfWeek,
    this.moodContext = const Value.absent(),
    required int createdAtMs,
  }) : trackId = Value(trackId),
       eventType = Value(eventType),
       reward = Value(reward),
       hourOfDay = Value(hourOfDay),
       dayOfWeek = Value(dayOfWeek),
       createdAtMs = Value(createdAtMs);
  static Insertable<InteractionEventRow> custom({
    Expression<int>? id,
    Expression<String>? trackId,
    Expression<String>? eventType,
    Expression<double>? reward,
    Expression<int>? hourOfDay,
    Expression<int>? dayOfWeek,
    Expression<String>? moodContext,
    Expression<int>? createdAtMs,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (trackId != null) 'track_id': trackId,
      if (eventType != null) 'event_type': eventType,
      if (reward != null) 'reward': reward,
      if (hourOfDay != null) 'hour_of_day': hourOfDay,
      if (dayOfWeek != null) 'day_of_week': dayOfWeek,
      if (moodContext != null) 'mood_context': moodContext,
      if (createdAtMs != null) 'created_at_ms': createdAtMs,
    });
  }

  InteractionEventsCompanion copyWith({
    Value<int>? id,
    Value<String>? trackId,
    Value<String>? eventType,
    Value<double>? reward,
    Value<int>? hourOfDay,
    Value<int>? dayOfWeek,
    Value<String?>? moodContext,
    Value<int>? createdAtMs,
  }) {
    return InteractionEventsCompanion(
      id: id ?? this.id,
      trackId: trackId ?? this.trackId,
      eventType: eventType ?? this.eventType,
      reward: reward ?? this.reward,
      hourOfDay: hourOfDay ?? this.hourOfDay,
      dayOfWeek: dayOfWeek ?? this.dayOfWeek,
      moodContext: moodContext ?? this.moodContext,
      createdAtMs: createdAtMs ?? this.createdAtMs,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (trackId.present) {
      map['track_id'] = Variable<String>(trackId.value);
    }
    if (eventType.present) {
      map['event_type'] = Variable<String>(eventType.value);
    }
    if (reward.present) {
      map['reward'] = Variable<double>(reward.value);
    }
    if (hourOfDay.present) {
      map['hour_of_day'] = Variable<int>(hourOfDay.value);
    }
    if (dayOfWeek.present) {
      map['day_of_week'] = Variable<int>(dayOfWeek.value);
    }
    if (moodContext.present) {
      map['mood_context'] = Variable<String>(moodContext.value);
    }
    if (createdAtMs.present) {
      map['created_at_ms'] = Variable<int>(createdAtMs.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('InteractionEventsCompanion(')
          ..write('id: $id, ')
          ..write('trackId: $trackId, ')
          ..write('eventType: $eventType, ')
          ..write('reward: $reward, ')
          ..write('hourOfDay: $hourOfDay, ')
          ..write('dayOfWeek: $dayOfWeek, ')
          ..write('moodContext: $moodContext, ')
          ..write('createdAtMs: $createdAtMs')
          ..write(')'))
        .toString();
  }
}

class $AiModelStateTable extends AiModelState
    with TableInfo<$AiModelStateTable, AiModelStateRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $AiModelStateTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _singletonIdMeta = const VerificationMeta(
    'singletonId',
  );
  @override
  late final GeneratedColumn<int> singletonId = GeneratedColumn<int>(
    'singleton_id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(1),
  );
  static const VerificationMeta _stateJsonMeta = const VerificationMeta(
    'stateJson',
  );
  @override
  late final GeneratedColumn<String> stateJson = GeneratedColumn<String>(
    'state_json',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _trainedEventCountMeta = const VerificationMeta(
    'trainedEventCount',
  );
  @override
  late final GeneratedColumn<int> trainedEventCount = GeneratedColumn<int>(
    'trained_event_count',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _updatedAtMsMeta = const VerificationMeta(
    'updatedAtMs',
  );
  @override
  late final GeneratedColumn<int> updatedAtMs = GeneratedColumn<int>(
    'updated_at_ms',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    singletonId,
    stateJson,
    trainedEventCount,
    updatedAtMs,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'ai_model_state';
  @override
  VerificationContext validateIntegrity(
    Insertable<AiModelStateRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('singleton_id')) {
      context.handle(
        _singletonIdMeta,
        singletonId.isAcceptableOrUnknown(
          data['singleton_id']!,
          _singletonIdMeta,
        ),
      );
    }
    if (data.containsKey('state_json')) {
      context.handle(
        _stateJsonMeta,
        stateJson.isAcceptableOrUnknown(data['state_json']!, _stateJsonMeta),
      );
    } else if (isInserting) {
      context.missing(_stateJsonMeta);
    }
    if (data.containsKey('trained_event_count')) {
      context.handle(
        _trainedEventCountMeta,
        trainedEventCount.isAcceptableOrUnknown(
          data['trained_event_count']!,
          _trainedEventCountMeta,
        ),
      );
    }
    if (data.containsKey('updated_at_ms')) {
      context.handle(
        _updatedAtMsMeta,
        updatedAtMs.isAcceptableOrUnknown(
          data['updated_at_ms']!,
          _updatedAtMsMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_updatedAtMsMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {singletonId};
  @override
  AiModelStateRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return AiModelStateRow(
      singletonId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}singleton_id'],
      )!,
      stateJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}state_json'],
      )!,
      trainedEventCount: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}trained_event_count'],
      )!,
      updatedAtMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}updated_at_ms'],
      )!,
    );
  }

  @override
  $AiModelStateTable createAlias(String alias) {
    return $AiModelStateTable(attachedDatabase, alias);
  }
}

class AiModelStateRow extends DataClass implements Insertable<AiModelStateRow> {
  final int singletonId;
  final String stateJson;
  final int trainedEventCount;
  final int updatedAtMs;
  const AiModelStateRow({
    required this.singletonId,
    required this.stateJson,
    required this.trainedEventCount,
    required this.updatedAtMs,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['singleton_id'] = Variable<int>(singletonId);
    map['state_json'] = Variable<String>(stateJson);
    map['trained_event_count'] = Variable<int>(trainedEventCount);
    map['updated_at_ms'] = Variable<int>(updatedAtMs);
    return map;
  }

  AiModelStateCompanion toCompanion(bool nullToAbsent) {
    return AiModelStateCompanion(
      singletonId: Value(singletonId),
      stateJson: Value(stateJson),
      trainedEventCount: Value(trainedEventCount),
      updatedAtMs: Value(updatedAtMs),
    );
  }

  factory AiModelStateRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return AiModelStateRow(
      singletonId: serializer.fromJson<int>(json['singletonId']),
      stateJson: serializer.fromJson<String>(json['stateJson']),
      trainedEventCount: serializer.fromJson<int>(json['trainedEventCount']),
      updatedAtMs: serializer.fromJson<int>(json['updatedAtMs']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'singletonId': serializer.toJson<int>(singletonId),
      'stateJson': serializer.toJson<String>(stateJson),
      'trainedEventCount': serializer.toJson<int>(trainedEventCount),
      'updatedAtMs': serializer.toJson<int>(updatedAtMs),
    };
  }

  AiModelStateRow copyWith({
    int? singletonId,
    String? stateJson,
    int? trainedEventCount,
    int? updatedAtMs,
  }) => AiModelStateRow(
    singletonId: singletonId ?? this.singletonId,
    stateJson: stateJson ?? this.stateJson,
    trainedEventCount: trainedEventCount ?? this.trainedEventCount,
    updatedAtMs: updatedAtMs ?? this.updatedAtMs,
  );
  AiModelStateRow copyWithCompanion(AiModelStateCompanion data) {
    return AiModelStateRow(
      singletonId: data.singletonId.present
          ? data.singletonId.value
          : this.singletonId,
      stateJson: data.stateJson.present ? data.stateJson.value : this.stateJson,
      trainedEventCount: data.trainedEventCount.present
          ? data.trainedEventCount.value
          : this.trainedEventCount,
      updatedAtMs: data.updatedAtMs.present
          ? data.updatedAtMs.value
          : this.updatedAtMs,
    );
  }

  @override
  String toString() {
    return (StringBuffer('AiModelStateRow(')
          ..write('singletonId: $singletonId, ')
          ..write('stateJson: $stateJson, ')
          ..write('trainedEventCount: $trainedEventCount, ')
          ..write('updatedAtMs: $updatedAtMs')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(singletonId, stateJson, trainedEventCount, updatedAtMs);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is AiModelStateRow &&
          other.singletonId == this.singletonId &&
          other.stateJson == this.stateJson &&
          other.trainedEventCount == this.trainedEventCount &&
          other.updatedAtMs == this.updatedAtMs);
}

class AiModelStateCompanion extends UpdateCompanion<AiModelStateRow> {
  final Value<int> singletonId;
  final Value<String> stateJson;
  final Value<int> trainedEventCount;
  final Value<int> updatedAtMs;
  const AiModelStateCompanion({
    this.singletonId = const Value.absent(),
    this.stateJson = const Value.absent(),
    this.trainedEventCount = const Value.absent(),
    this.updatedAtMs = const Value.absent(),
  });
  AiModelStateCompanion.insert({
    this.singletonId = const Value.absent(),
    required String stateJson,
    this.trainedEventCount = const Value.absent(),
    required int updatedAtMs,
  }) : stateJson = Value(stateJson),
       updatedAtMs = Value(updatedAtMs);
  static Insertable<AiModelStateRow> custom({
    Expression<int>? singletonId,
    Expression<String>? stateJson,
    Expression<int>? trainedEventCount,
    Expression<int>? updatedAtMs,
  }) {
    return RawValuesInsertable({
      if (singletonId != null) 'singleton_id': singletonId,
      if (stateJson != null) 'state_json': stateJson,
      if (trainedEventCount != null) 'trained_event_count': trainedEventCount,
      if (updatedAtMs != null) 'updated_at_ms': updatedAtMs,
    });
  }

  AiModelStateCompanion copyWith({
    Value<int>? singletonId,
    Value<String>? stateJson,
    Value<int>? trainedEventCount,
    Value<int>? updatedAtMs,
  }) {
    return AiModelStateCompanion(
      singletonId: singletonId ?? this.singletonId,
      stateJson: stateJson ?? this.stateJson,
      trainedEventCount: trainedEventCount ?? this.trainedEventCount,
      updatedAtMs: updatedAtMs ?? this.updatedAtMs,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (singletonId.present) {
      map['singleton_id'] = Variable<int>(singletonId.value);
    }
    if (stateJson.present) {
      map['state_json'] = Variable<String>(stateJson.value);
    }
    if (trainedEventCount.present) {
      map['trained_event_count'] = Variable<int>(trainedEventCount.value);
    }
    if (updatedAtMs.present) {
      map['updated_at_ms'] = Variable<int>(updatedAtMs.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('AiModelStateCompanion(')
          ..write('singletonId: $singletonId, ')
          ..write('stateJson: $stateJson, ')
          ..write('trainedEventCount: $trainedEventCount, ')
          ..write('updatedAtMs: $updatedAtMs')
          ..write(')'))
        .toString();
  }
}

class $DeviceDspProfilesTable extends DeviceDspProfiles
    with TableInfo<$DeviceDspProfilesTable, DeviceDspProfileRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $DeviceDspProfilesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _deviceIdMeta = const VerificationMeta(
    'deviceId',
  );
  @override
  late final GeneratedColumn<String> deviceId = GeneratedColumn<String>(
    'device_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _profileJsonMeta = const VerificationMeta(
    'profileJson',
  );
  @override
  late final GeneratedColumn<String> profileJson = GeneratedColumn<String>(
    'profile_json',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _updatedAtMsMeta = const VerificationMeta(
    'updatedAtMs',
  );
  @override
  late final GeneratedColumn<int> updatedAtMs = GeneratedColumn<int>(
    'updated_at_ms',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [deviceId, profileJson, updatedAtMs];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'device_dsp_profiles';
  @override
  VerificationContext validateIntegrity(
    Insertable<DeviceDspProfileRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('device_id')) {
      context.handle(
        _deviceIdMeta,
        deviceId.isAcceptableOrUnknown(data['device_id']!, _deviceIdMeta),
      );
    } else if (isInserting) {
      context.missing(_deviceIdMeta);
    }
    if (data.containsKey('profile_json')) {
      context.handle(
        _profileJsonMeta,
        profileJson.isAcceptableOrUnknown(
          data['profile_json']!,
          _profileJsonMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_profileJsonMeta);
    }
    if (data.containsKey('updated_at_ms')) {
      context.handle(
        _updatedAtMsMeta,
        updatedAtMs.isAcceptableOrUnknown(
          data['updated_at_ms']!,
          _updatedAtMsMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_updatedAtMsMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {deviceId};
  @override
  DeviceDspProfileRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return DeviceDspProfileRow(
      deviceId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}device_id'],
      )!,
      profileJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}profile_json'],
      )!,
      updatedAtMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}updated_at_ms'],
      )!,
    );
  }

  @override
  $DeviceDspProfilesTable createAlias(String alias) {
    return $DeviceDspProfilesTable(attachedDatabase, alias);
  }
}

class DeviceDspProfileRow extends DataClass
    implements Insertable<DeviceDspProfileRow> {
  final String deviceId;
  final String profileJson;
  final int updatedAtMs;
  const DeviceDspProfileRow({
    required this.deviceId,
    required this.profileJson,
    required this.updatedAtMs,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['device_id'] = Variable<String>(deviceId);
    map['profile_json'] = Variable<String>(profileJson);
    map['updated_at_ms'] = Variable<int>(updatedAtMs);
    return map;
  }

  DeviceDspProfilesCompanion toCompanion(bool nullToAbsent) {
    return DeviceDspProfilesCompanion(
      deviceId: Value(deviceId),
      profileJson: Value(profileJson),
      updatedAtMs: Value(updatedAtMs),
    );
  }

  factory DeviceDspProfileRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return DeviceDspProfileRow(
      deviceId: serializer.fromJson<String>(json['deviceId']),
      profileJson: serializer.fromJson<String>(json['profileJson']),
      updatedAtMs: serializer.fromJson<int>(json['updatedAtMs']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'deviceId': serializer.toJson<String>(deviceId),
      'profileJson': serializer.toJson<String>(profileJson),
      'updatedAtMs': serializer.toJson<int>(updatedAtMs),
    };
  }

  DeviceDspProfileRow copyWith({
    String? deviceId,
    String? profileJson,
    int? updatedAtMs,
  }) => DeviceDspProfileRow(
    deviceId: deviceId ?? this.deviceId,
    profileJson: profileJson ?? this.profileJson,
    updatedAtMs: updatedAtMs ?? this.updatedAtMs,
  );
  DeviceDspProfileRow copyWithCompanion(DeviceDspProfilesCompanion data) {
    return DeviceDspProfileRow(
      deviceId: data.deviceId.present ? data.deviceId.value : this.deviceId,
      profileJson: data.profileJson.present
          ? data.profileJson.value
          : this.profileJson,
      updatedAtMs: data.updatedAtMs.present
          ? data.updatedAtMs.value
          : this.updatedAtMs,
    );
  }

  @override
  String toString() {
    return (StringBuffer('DeviceDspProfileRow(')
          ..write('deviceId: $deviceId, ')
          ..write('profileJson: $profileJson, ')
          ..write('updatedAtMs: $updatedAtMs')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(deviceId, profileJson, updatedAtMs);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is DeviceDspProfileRow &&
          other.deviceId == this.deviceId &&
          other.profileJson == this.profileJson &&
          other.updatedAtMs == this.updatedAtMs);
}

class DeviceDspProfilesCompanion extends UpdateCompanion<DeviceDspProfileRow> {
  final Value<String> deviceId;
  final Value<String> profileJson;
  final Value<int> updatedAtMs;
  final Value<int> rowid;
  const DeviceDspProfilesCompanion({
    this.deviceId = const Value.absent(),
    this.profileJson = const Value.absent(),
    this.updatedAtMs = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  DeviceDspProfilesCompanion.insert({
    required String deviceId,
    required String profileJson,
    required int updatedAtMs,
    this.rowid = const Value.absent(),
  }) : deviceId = Value(deviceId),
       profileJson = Value(profileJson),
       updatedAtMs = Value(updatedAtMs);
  static Insertable<DeviceDspProfileRow> custom({
    Expression<String>? deviceId,
    Expression<String>? profileJson,
    Expression<int>? updatedAtMs,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (deviceId != null) 'device_id': deviceId,
      if (profileJson != null) 'profile_json': profileJson,
      if (updatedAtMs != null) 'updated_at_ms': updatedAtMs,
      if (rowid != null) 'rowid': rowid,
    });
  }

  DeviceDspProfilesCompanion copyWith({
    Value<String>? deviceId,
    Value<String>? profileJson,
    Value<int>? updatedAtMs,
    Value<int>? rowid,
  }) {
    return DeviceDspProfilesCompanion(
      deviceId: deviceId ?? this.deviceId,
      profileJson: profileJson ?? this.profileJson,
      updatedAtMs: updatedAtMs ?? this.updatedAtMs,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (deviceId.present) {
      map['device_id'] = Variable<String>(deviceId.value);
    }
    if (profileJson.present) {
      map['profile_json'] = Variable<String>(profileJson.value);
    }
    if (updatedAtMs.present) {
      map['updated_at_ms'] = Variable<int>(updatedAtMs.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('DeviceDspProfilesCompanion(')
          ..write('deviceId: $deviceId, ')
          ..write('profileJson: $profileJson, ')
          ..write('updatedAtMs: $updatedAtMs, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $LayoutConfigsTable extends LayoutConfigs
    with TableInfo<$LayoutConfigsTable, LayoutConfigRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $LayoutConfigsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _screenIdMeta = const VerificationMeta(
    'screenId',
  );
  @override
  late final GeneratedColumn<String> screenId = GeneratedColumn<String>(
    'screen_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _configJsonMeta = const VerificationMeta(
    'configJson',
  );
  @override
  late final GeneratedColumn<String> configJson = GeneratedColumn<String>(
    'config_json',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _updatedAtMsMeta = const VerificationMeta(
    'updatedAtMs',
  );
  @override
  late final GeneratedColumn<int> updatedAtMs = GeneratedColumn<int>(
    'updated_at_ms',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [screenId, configJson, updatedAtMs];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'layout_configs';
  @override
  VerificationContext validateIntegrity(
    Insertable<LayoutConfigRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('screen_id')) {
      context.handle(
        _screenIdMeta,
        screenId.isAcceptableOrUnknown(data['screen_id']!, _screenIdMeta),
      );
    } else if (isInserting) {
      context.missing(_screenIdMeta);
    }
    if (data.containsKey('config_json')) {
      context.handle(
        _configJsonMeta,
        configJson.isAcceptableOrUnknown(data['config_json']!, _configJsonMeta),
      );
    } else if (isInserting) {
      context.missing(_configJsonMeta);
    }
    if (data.containsKey('updated_at_ms')) {
      context.handle(
        _updatedAtMsMeta,
        updatedAtMs.isAcceptableOrUnknown(
          data['updated_at_ms']!,
          _updatedAtMsMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_updatedAtMsMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {screenId};
  @override
  LayoutConfigRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return LayoutConfigRow(
      screenId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}screen_id'],
      )!,
      configJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}config_json'],
      )!,
      updatedAtMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}updated_at_ms'],
      )!,
    );
  }

  @override
  $LayoutConfigsTable createAlias(String alias) {
    return $LayoutConfigsTable(attachedDatabase, alias);
  }
}

class LayoutConfigRow extends DataClass implements Insertable<LayoutConfigRow> {
  final String screenId;
  final String configJson;
  final int updatedAtMs;
  const LayoutConfigRow({
    required this.screenId,
    required this.configJson,
    required this.updatedAtMs,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['screen_id'] = Variable<String>(screenId);
    map['config_json'] = Variable<String>(configJson);
    map['updated_at_ms'] = Variable<int>(updatedAtMs);
    return map;
  }

  LayoutConfigsCompanion toCompanion(bool nullToAbsent) {
    return LayoutConfigsCompanion(
      screenId: Value(screenId),
      configJson: Value(configJson),
      updatedAtMs: Value(updatedAtMs),
    );
  }

  factory LayoutConfigRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return LayoutConfigRow(
      screenId: serializer.fromJson<String>(json['screenId']),
      configJson: serializer.fromJson<String>(json['configJson']),
      updatedAtMs: serializer.fromJson<int>(json['updatedAtMs']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'screenId': serializer.toJson<String>(screenId),
      'configJson': serializer.toJson<String>(configJson),
      'updatedAtMs': serializer.toJson<int>(updatedAtMs),
    };
  }

  LayoutConfigRow copyWith({
    String? screenId,
    String? configJson,
    int? updatedAtMs,
  }) => LayoutConfigRow(
    screenId: screenId ?? this.screenId,
    configJson: configJson ?? this.configJson,
    updatedAtMs: updatedAtMs ?? this.updatedAtMs,
  );
  LayoutConfigRow copyWithCompanion(LayoutConfigsCompanion data) {
    return LayoutConfigRow(
      screenId: data.screenId.present ? data.screenId.value : this.screenId,
      configJson: data.configJson.present
          ? data.configJson.value
          : this.configJson,
      updatedAtMs: data.updatedAtMs.present
          ? data.updatedAtMs.value
          : this.updatedAtMs,
    );
  }

  @override
  String toString() {
    return (StringBuffer('LayoutConfigRow(')
          ..write('screenId: $screenId, ')
          ..write('configJson: $configJson, ')
          ..write('updatedAtMs: $updatedAtMs')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(screenId, configJson, updatedAtMs);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is LayoutConfigRow &&
          other.screenId == this.screenId &&
          other.configJson == this.configJson &&
          other.updatedAtMs == this.updatedAtMs);
}

class LayoutConfigsCompanion extends UpdateCompanion<LayoutConfigRow> {
  final Value<String> screenId;
  final Value<String> configJson;
  final Value<int> updatedAtMs;
  final Value<int> rowid;
  const LayoutConfigsCompanion({
    this.screenId = const Value.absent(),
    this.configJson = const Value.absent(),
    this.updatedAtMs = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  LayoutConfigsCompanion.insert({
    required String screenId,
    required String configJson,
    required int updatedAtMs,
    this.rowid = const Value.absent(),
  }) : screenId = Value(screenId),
       configJson = Value(configJson),
       updatedAtMs = Value(updatedAtMs);
  static Insertable<LayoutConfigRow> custom({
    Expression<String>? screenId,
    Expression<String>? configJson,
    Expression<int>? updatedAtMs,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (screenId != null) 'screen_id': screenId,
      if (configJson != null) 'config_json': configJson,
      if (updatedAtMs != null) 'updated_at_ms': updatedAtMs,
      if (rowid != null) 'rowid': rowid,
    });
  }

  LayoutConfigsCompanion copyWith({
    Value<String>? screenId,
    Value<String>? configJson,
    Value<int>? updatedAtMs,
    Value<int>? rowid,
  }) {
    return LayoutConfigsCompanion(
      screenId: screenId ?? this.screenId,
      configJson: configJson ?? this.configJson,
      updatedAtMs: updatedAtMs ?? this.updatedAtMs,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (screenId.present) {
      map['screen_id'] = Variable<String>(screenId.value);
    }
    if (configJson.present) {
      map['config_json'] = Variable<String>(configJson.value);
    }
    if (updatedAtMs.present) {
      map['updated_at_ms'] = Variable<int>(updatedAtMs.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('LayoutConfigsCompanion(')
          ..write('screenId: $screenId, ')
          ..write('configJson: $configJson, ')
          ..write('updatedAtMs: $updatedAtMs, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $InstalledPluginsTable extends InstalledPlugins
    with TableInfo<$InstalledPluginsTable, InstalledPluginRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $InstalledPluginsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _pluginIdMeta = const VerificationMeta(
    'pluginId',
  );
  @override
  late final GeneratedColumn<String> pluginId = GeneratedColumn<String>(
    'plugin_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _manifestJsonMeta = const VerificationMeta(
    'manifestJson',
  );
  @override
  late final GeneratedColumn<String> manifestJson = GeneratedColumn<String>(
    'manifest_json',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _installDirPathMeta = const VerificationMeta(
    'installDirPath',
  );
  @override
  late final GeneratedColumn<String> installDirPath = GeneratedColumn<String>(
    'install_dir_path',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _enabledMeta = const VerificationMeta(
    'enabled',
  );
  @override
  late final GeneratedColumn<bool> enabled = GeneratedColumn<bool>(
    'enabled',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("enabled" IN (0, 1))',
    ),
    defaultValue: const Constant(true),
  );
  static const VerificationMeta _priorityOrderMeta = const VerificationMeta(
    'priorityOrder',
  );
  @override
  late final GeneratedColumn<int> priorityOrder = GeneratedColumn<int>(
    'priority_order',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _configJsonMeta = const VerificationMeta(
    'configJson',
  );
  @override
  late final GeneratedColumn<String> configJson = GeneratedColumn<String>(
    'config_json',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('{}'),
  );
  static const VerificationMeta _installedAtMsMeta = const VerificationMeta(
    'installedAtMs',
  );
  @override
  late final GeneratedColumn<int> installedAtMs = GeneratedColumn<int>(
    'installed_at_ms',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    pluginId,
    manifestJson,
    installDirPath,
    enabled,
    priorityOrder,
    configJson,
    installedAtMs,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'installed_plugins';
  @override
  VerificationContext validateIntegrity(
    Insertable<InstalledPluginRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('plugin_id')) {
      context.handle(
        _pluginIdMeta,
        pluginId.isAcceptableOrUnknown(data['plugin_id']!, _pluginIdMeta),
      );
    } else if (isInserting) {
      context.missing(_pluginIdMeta);
    }
    if (data.containsKey('manifest_json')) {
      context.handle(
        _manifestJsonMeta,
        manifestJson.isAcceptableOrUnknown(
          data['manifest_json']!,
          _manifestJsonMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_manifestJsonMeta);
    }
    if (data.containsKey('install_dir_path')) {
      context.handle(
        _installDirPathMeta,
        installDirPath.isAcceptableOrUnknown(
          data['install_dir_path']!,
          _installDirPathMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_installDirPathMeta);
    }
    if (data.containsKey('enabled')) {
      context.handle(
        _enabledMeta,
        enabled.isAcceptableOrUnknown(data['enabled']!, _enabledMeta),
      );
    }
    if (data.containsKey('priority_order')) {
      context.handle(
        _priorityOrderMeta,
        priorityOrder.isAcceptableOrUnknown(
          data['priority_order']!,
          _priorityOrderMeta,
        ),
      );
    }
    if (data.containsKey('config_json')) {
      context.handle(
        _configJsonMeta,
        configJson.isAcceptableOrUnknown(data['config_json']!, _configJsonMeta),
      );
    }
    if (data.containsKey('installed_at_ms')) {
      context.handle(
        _installedAtMsMeta,
        installedAtMs.isAcceptableOrUnknown(
          data['installed_at_ms']!,
          _installedAtMsMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_installedAtMsMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {pluginId};
  @override
  InstalledPluginRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return InstalledPluginRow(
      pluginId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}plugin_id'],
      )!,
      manifestJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}manifest_json'],
      )!,
      installDirPath: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}install_dir_path'],
      )!,
      enabled: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}enabled'],
      )!,
      priorityOrder: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}priority_order'],
      )!,
      configJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}config_json'],
      )!,
      installedAtMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}installed_at_ms'],
      )!,
    );
  }

  @override
  $InstalledPluginsTable createAlias(String alias) {
    return $InstalledPluginsTable(attachedDatabase, alias);
  }
}

class InstalledPluginRow extends DataClass
    implements Insertable<InstalledPluginRow> {
  final String pluginId;
  final String manifestJson;
  final String installDirPath;
  final bool enabled;
  final int priorityOrder;
  final String configJson;
  final int installedAtMs;
  const InstalledPluginRow({
    required this.pluginId,
    required this.manifestJson,
    required this.installDirPath,
    required this.enabled,
    required this.priorityOrder,
    required this.configJson,
    required this.installedAtMs,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['plugin_id'] = Variable<String>(pluginId);
    map['manifest_json'] = Variable<String>(manifestJson);
    map['install_dir_path'] = Variable<String>(installDirPath);
    map['enabled'] = Variable<bool>(enabled);
    map['priority_order'] = Variable<int>(priorityOrder);
    map['config_json'] = Variable<String>(configJson);
    map['installed_at_ms'] = Variable<int>(installedAtMs);
    return map;
  }

  InstalledPluginsCompanion toCompanion(bool nullToAbsent) {
    return InstalledPluginsCompanion(
      pluginId: Value(pluginId),
      manifestJson: Value(manifestJson),
      installDirPath: Value(installDirPath),
      enabled: Value(enabled),
      priorityOrder: Value(priorityOrder),
      configJson: Value(configJson),
      installedAtMs: Value(installedAtMs),
    );
  }

  factory InstalledPluginRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return InstalledPluginRow(
      pluginId: serializer.fromJson<String>(json['pluginId']),
      manifestJson: serializer.fromJson<String>(json['manifestJson']),
      installDirPath: serializer.fromJson<String>(json['installDirPath']),
      enabled: serializer.fromJson<bool>(json['enabled']),
      priorityOrder: serializer.fromJson<int>(json['priorityOrder']),
      configJson: serializer.fromJson<String>(json['configJson']),
      installedAtMs: serializer.fromJson<int>(json['installedAtMs']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'pluginId': serializer.toJson<String>(pluginId),
      'manifestJson': serializer.toJson<String>(manifestJson),
      'installDirPath': serializer.toJson<String>(installDirPath),
      'enabled': serializer.toJson<bool>(enabled),
      'priorityOrder': serializer.toJson<int>(priorityOrder),
      'configJson': serializer.toJson<String>(configJson),
      'installedAtMs': serializer.toJson<int>(installedAtMs),
    };
  }

  InstalledPluginRow copyWith({
    String? pluginId,
    String? manifestJson,
    String? installDirPath,
    bool? enabled,
    int? priorityOrder,
    String? configJson,
    int? installedAtMs,
  }) => InstalledPluginRow(
    pluginId: pluginId ?? this.pluginId,
    manifestJson: manifestJson ?? this.manifestJson,
    installDirPath: installDirPath ?? this.installDirPath,
    enabled: enabled ?? this.enabled,
    priorityOrder: priorityOrder ?? this.priorityOrder,
    configJson: configJson ?? this.configJson,
    installedAtMs: installedAtMs ?? this.installedAtMs,
  );
  InstalledPluginRow copyWithCompanion(InstalledPluginsCompanion data) {
    return InstalledPluginRow(
      pluginId: data.pluginId.present ? data.pluginId.value : this.pluginId,
      manifestJson: data.manifestJson.present
          ? data.manifestJson.value
          : this.manifestJson,
      installDirPath: data.installDirPath.present
          ? data.installDirPath.value
          : this.installDirPath,
      enabled: data.enabled.present ? data.enabled.value : this.enabled,
      priorityOrder: data.priorityOrder.present
          ? data.priorityOrder.value
          : this.priorityOrder,
      configJson: data.configJson.present
          ? data.configJson.value
          : this.configJson,
      installedAtMs: data.installedAtMs.present
          ? data.installedAtMs.value
          : this.installedAtMs,
    );
  }

  @override
  String toString() {
    return (StringBuffer('InstalledPluginRow(')
          ..write('pluginId: $pluginId, ')
          ..write('manifestJson: $manifestJson, ')
          ..write('installDirPath: $installDirPath, ')
          ..write('enabled: $enabled, ')
          ..write('priorityOrder: $priorityOrder, ')
          ..write('configJson: $configJson, ')
          ..write('installedAtMs: $installedAtMs')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    pluginId,
    manifestJson,
    installDirPath,
    enabled,
    priorityOrder,
    configJson,
    installedAtMs,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is InstalledPluginRow &&
          other.pluginId == this.pluginId &&
          other.manifestJson == this.manifestJson &&
          other.installDirPath == this.installDirPath &&
          other.enabled == this.enabled &&
          other.priorityOrder == this.priorityOrder &&
          other.configJson == this.configJson &&
          other.installedAtMs == this.installedAtMs);
}

class InstalledPluginsCompanion extends UpdateCompanion<InstalledPluginRow> {
  final Value<String> pluginId;
  final Value<String> manifestJson;
  final Value<String> installDirPath;
  final Value<bool> enabled;
  final Value<int> priorityOrder;
  final Value<String> configJson;
  final Value<int> installedAtMs;
  final Value<int> rowid;
  const InstalledPluginsCompanion({
    this.pluginId = const Value.absent(),
    this.manifestJson = const Value.absent(),
    this.installDirPath = const Value.absent(),
    this.enabled = const Value.absent(),
    this.priorityOrder = const Value.absent(),
    this.configJson = const Value.absent(),
    this.installedAtMs = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  InstalledPluginsCompanion.insert({
    required String pluginId,
    required String manifestJson,
    required String installDirPath,
    this.enabled = const Value.absent(),
    this.priorityOrder = const Value.absent(),
    this.configJson = const Value.absent(),
    required int installedAtMs,
    this.rowid = const Value.absent(),
  }) : pluginId = Value(pluginId),
       manifestJson = Value(manifestJson),
       installDirPath = Value(installDirPath),
       installedAtMs = Value(installedAtMs);
  static Insertable<InstalledPluginRow> custom({
    Expression<String>? pluginId,
    Expression<String>? manifestJson,
    Expression<String>? installDirPath,
    Expression<bool>? enabled,
    Expression<int>? priorityOrder,
    Expression<String>? configJson,
    Expression<int>? installedAtMs,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (pluginId != null) 'plugin_id': pluginId,
      if (manifestJson != null) 'manifest_json': manifestJson,
      if (installDirPath != null) 'install_dir_path': installDirPath,
      if (enabled != null) 'enabled': enabled,
      if (priorityOrder != null) 'priority_order': priorityOrder,
      if (configJson != null) 'config_json': configJson,
      if (installedAtMs != null) 'installed_at_ms': installedAtMs,
      if (rowid != null) 'rowid': rowid,
    });
  }

  InstalledPluginsCompanion copyWith({
    Value<String>? pluginId,
    Value<String>? manifestJson,
    Value<String>? installDirPath,
    Value<bool>? enabled,
    Value<int>? priorityOrder,
    Value<String>? configJson,
    Value<int>? installedAtMs,
    Value<int>? rowid,
  }) {
    return InstalledPluginsCompanion(
      pluginId: pluginId ?? this.pluginId,
      manifestJson: manifestJson ?? this.manifestJson,
      installDirPath: installDirPath ?? this.installDirPath,
      enabled: enabled ?? this.enabled,
      priorityOrder: priorityOrder ?? this.priorityOrder,
      configJson: configJson ?? this.configJson,
      installedAtMs: installedAtMs ?? this.installedAtMs,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (pluginId.present) {
      map['plugin_id'] = Variable<String>(pluginId.value);
    }
    if (manifestJson.present) {
      map['manifest_json'] = Variable<String>(manifestJson.value);
    }
    if (installDirPath.present) {
      map['install_dir_path'] = Variable<String>(installDirPath.value);
    }
    if (enabled.present) {
      map['enabled'] = Variable<bool>(enabled.value);
    }
    if (priorityOrder.present) {
      map['priority_order'] = Variable<int>(priorityOrder.value);
    }
    if (configJson.present) {
      map['config_json'] = Variable<String>(configJson.value);
    }
    if (installedAtMs.present) {
      map['installed_at_ms'] = Variable<int>(installedAtMs.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('InstalledPluginsCompanion(')
          ..write('pluginId: $pluginId, ')
          ..write('manifestJson: $manifestJson, ')
          ..write('installDirPath: $installDirPath, ')
          ..write('enabled: $enabled, ')
          ..write('priorityOrder: $priorityOrder, ')
          ..write('configJson: $configJson, ')
          ..write('installedAtMs: $installedAtMs, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $PluginRepositoriesTable extends PluginRepositories
    with TableInfo<$PluginRepositoriesTable, PluginRepositoryRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $PluginRepositoriesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _urlMeta = const VerificationMeta('url');
  @override
  late final GeneratedColumn<String> url = GeneratedColumn<String>(
    'url',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _nameMeta = const VerificationMeta('name');
  @override
  late final GeneratedColumn<String> name = GeneratedColumn<String>(
    'name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _lastSyncedAtMsMeta = const VerificationMeta(
    'lastSyncedAtMs',
  );
  @override
  late final GeneratedColumn<int> lastSyncedAtMs = GeneratedColumn<int>(
    'last_synced_at_ms',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [url, name, lastSyncedAtMs];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'plugin_repositories';
  @override
  VerificationContext validateIntegrity(
    Insertable<PluginRepositoryRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('url')) {
      context.handle(
        _urlMeta,
        url.isAcceptableOrUnknown(data['url']!, _urlMeta),
      );
    } else if (isInserting) {
      context.missing(_urlMeta);
    }
    if (data.containsKey('name')) {
      context.handle(
        _nameMeta,
        name.isAcceptableOrUnknown(data['name']!, _nameMeta),
      );
    } else if (isInserting) {
      context.missing(_nameMeta);
    }
    if (data.containsKey('last_synced_at_ms')) {
      context.handle(
        _lastSyncedAtMsMeta,
        lastSyncedAtMs.isAcceptableOrUnknown(
          data['last_synced_at_ms']!,
          _lastSyncedAtMsMeta,
        ),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {url};
  @override
  PluginRepositoryRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return PluginRepositoryRow(
      url: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}url'],
      )!,
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      )!,
      lastSyncedAtMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}last_synced_at_ms'],
      ),
    );
  }

  @override
  $PluginRepositoriesTable createAlias(String alias) {
    return $PluginRepositoriesTable(attachedDatabase, alias);
  }
}

class PluginRepositoryRow extends DataClass
    implements Insertable<PluginRepositoryRow> {
  final String url;
  final String name;
  final int? lastSyncedAtMs;
  const PluginRepositoryRow({
    required this.url,
    required this.name,
    this.lastSyncedAtMs,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['url'] = Variable<String>(url);
    map['name'] = Variable<String>(name);
    if (!nullToAbsent || lastSyncedAtMs != null) {
      map['last_synced_at_ms'] = Variable<int>(lastSyncedAtMs);
    }
    return map;
  }

  PluginRepositoriesCompanion toCompanion(bool nullToAbsent) {
    return PluginRepositoriesCompanion(
      url: Value(url),
      name: Value(name),
      lastSyncedAtMs: lastSyncedAtMs == null && nullToAbsent
          ? const Value.absent()
          : Value(lastSyncedAtMs),
    );
  }

  factory PluginRepositoryRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return PluginRepositoryRow(
      url: serializer.fromJson<String>(json['url']),
      name: serializer.fromJson<String>(json['name']),
      lastSyncedAtMs: serializer.fromJson<int?>(json['lastSyncedAtMs']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'url': serializer.toJson<String>(url),
      'name': serializer.toJson<String>(name),
      'lastSyncedAtMs': serializer.toJson<int?>(lastSyncedAtMs),
    };
  }

  PluginRepositoryRow copyWith({
    String? url,
    String? name,
    Value<int?> lastSyncedAtMs = const Value.absent(),
  }) => PluginRepositoryRow(
    url: url ?? this.url,
    name: name ?? this.name,
    lastSyncedAtMs: lastSyncedAtMs.present
        ? lastSyncedAtMs.value
        : this.lastSyncedAtMs,
  );
  PluginRepositoryRow copyWithCompanion(PluginRepositoriesCompanion data) {
    return PluginRepositoryRow(
      url: data.url.present ? data.url.value : this.url,
      name: data.name.present ? data.name.value : this.name,
      lastSyncedAtMs: data.lastSyncedAtMs.present
          ? data.lastSyncedAtMs.value
          : this.lastSyncedAtMs,
    );
  }

  @override
  String toString() {
    return (StringBuffer('PluginRepositoryRow(')
          ..write('url: $url, ')
          ..write('name: $name, ')
          ..write('lastSyncedAtMs: $lastSyncedAtMs')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(url, name, lastSyncedAtMs);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is PluginRepositoryRow &&
          other.url == this.url &&
          other.name == this.name &&
          other.lastSyncedAtMs == this.lastSyncedAtMs);
}

class PluginRepositoriesCompanion extends UpdateCompanion<PluginRepositoryRow> {
  final Value<String> url;
  final Value<String> name;
  final Value<int?> lastSyncedAtMs;
  final Value<int> rowid;
  const PluginRepositoriesCompanion({
    this.url = const Value.absent(),
    this.name = const Value.absent(),
    this.lastSyncedAtMs = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  PluginRepositoriesCompanion.insert({
    required String url,
    required String name,
    this.lastSyncedAtMs = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : url = Value(url),
       name = Value(name);
  static Insertable<PluginRepositoryRow> custom({
    Expression<String>? url,
    Expression<String>? name,
    Expression<int>? lastSyncedAtMs,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (url != null) 'url': url,
      if (name != null) 'name': name,
      if (lastSyncedAtMs != null) 'last_synced_at_ms': lastSyncedAtMs,
      if (rowid != null) 'rowid': rowid,
    });
  }

  PluginRepositoriesCompanion copyWith({
    Value<String>? url,
    Value<String>? name,
    Value<int?>? lastSyncedAtMs,
    Value<int>? rowid,
  }) {
    return PluginRepositoriesCompanion(
      url: url ?? this.url,
      name: name ?? this.name,
      lastSyncedAtMs: lastSyncedAtMs ?? this.lastSyncedAtMs,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (url.present) {
      map['url'] = Variable<String>(url.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (lastSyncedAtMs.present) {
      map['last_synced_at_ms'] = Variable<int>(lastSyncedAtMs.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('PluginRepositoriesCompanion(')
          ..write('url: $url, ')
          ..write('name: $name, ')
          ..write('lastSyncedAtMs: $lastSyncedAtMs, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $SmartPlaylistsTable extends SmartPlaylists
    with TableInfo<$SmartPlaylistsTable, SmartPlaylist> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $SmartPlaylistsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _nameMeta = const VerificationMeta('name');
  @override
  late final GeneratedColumn<String> name = GeneratedColumn<String>(
    'name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _rulesJsonMeta = const VerificationMeta(
    'rulesJson',
  );
  @override
  late final GeneratedColumn<String> rulesJson = GeneratedColumn<String>(
    'rules_json',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _updatedAtMsMeta = const VerificationMeta(
    'updatedAtMs',
  );
  @override
  late final GeneratedColumn<int> updatedAtMs = GeneratedColumn<int>(
    'updated_at_ms',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [id, name, rulesJson, updatedAtMs];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'smart_playlists';
  @override
  VerificationContext validateIntegrity(
    Insertable<SmartPlaylist> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('name')) {
      context.handle(
        _nameMeta,
        name.isAcceptableOrUnknown(data['name']!, _nameMeta),
      );
    } else if (isInserting) {
      context.missing(_nameMeta);
    }
    if (data.containsKey('rules_json')) {
      context.handle(
        _rulesJsonMeta,
        rulesJson.isAcceptableOrUnknown(data['rules_json']!, _rulesJsonMeta),
      );
    } else if (isInserting) {
      context.missing(_rulesJsonMeta);
    }
    if (data.containsKey('updated_at_ms')) {
      context.handle(
        _updatedAtMsMeta,
        updatedAtMs.isAcceptableOrUnknown(
          data['updated_at_ms']!,
          _updatedAtMsMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_updatedAtMsMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  SmartPlaylist map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return SmartPlaylist(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      )!,
      rulesJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}rules_json'],
      )!,
      updatedAtMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}updated_at_ms'],
      )!,
    );
  }

  @override
  $SmartPlaylistsTable createAlias(String alias) {
    return $SmartPlaylistsTable(attachedDatabase, alias);
  }
}

class SmartPlaylist extends DataClass implements Insertable<SmartPlaylist> {
  final String id;
  final String name;
  final String rulesJson;
  final int updatedAtMs;
  const SmartPlaylist({
    required this.id,
    required this.name,
    required this.rulesJson,
    required this.updatedAtMs,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['name'] = Variable<String>(name);
    map['rules_json'] = Variable<String>(rulesJson);
    map['updated_at_ms'] = Variable<int>(updatedAtMs);
    return map;
  }

  SmartPlaylistsCompanion toCompanion(bool nullToAbsent) {
    return SmartPlaylistsCompanion(
      id: Value(id),
      name: Value(name),
      rulesJson: Value(rulesJson),
      updatedAtMs: Value(updatedAtMs),
    );
  }

  factory SmartPlaylist.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return SmartPlaylist(
      id: serializer.fromJson<String>(json['id']),
      name: serializer.fromJson<String>(json['name']),
      rulesJson: serializer.fromJson<String>(json['rulesJson']),
      updatedAtMs: serializer.fromJson<int>(json['updatedAtMs']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'name': serializer.toJson<String>(name),
      'rulesJson': serializer.toJson<String>(rulesJson),
      'updatedAtMs': serializer.toJson<int>(updatedAtMs),
    };
  }

  SmartPlaylist copyWith({
    String? id,
    String? name,
    String? rulesJson,
    int? updatedAtMs,
  }) => SmartPlaylist(
    id: id ?? this.id,
    name: name ?? this.name,
    rulesJson: rulesJson ?? this.rulesJson,
    updatedAtMs: updatedAtMs ?? this.updatedAtMs,
  );
  SmartPlaylist copyWithCompanion(SmartPlaylistsCompanion data) {
    return SmartPlaylist(
      id: data.id.present ? data.id.value : this.id,
      name: data.name.present ? data.name.value : this.name,
      rulesJson: data.rulesJson.present ? data.rulesJson.value : this.rulesJson,
      updatedAtMs: data.updatedAtMs.present
          ? data.updatedAtMs.value
          : this.updatedAtMs,
    );
  }

  @override
  String toString() {
    return (StringBuffer('SmartPlaylist(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('rulesJson: $rulesJson, ')
          ..write('updatedAtMs: $updatedAtMs')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, name, rulesJson, updatedAtMs);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is SmartPlaylist &&
          other.id == this.id &&
          other.name == this.name &&
          other.rulesJson == this.rulesJson &&
          other.updatedAtMs == this.updatedAtMs);
}

class SmartPlaylistsCompanion extends UpdateCompanion<SmartPlaylist> {
  final Value<String> id;
  final Value<String> name;
  final Value<String> rulesJson;
  final Value<int> updatedAtMs;
  final Value<int> rowid;
  const SmartPlaylistsCompanion({
    this.id = const Value.absent(),
    this.name = const Value.absent(),
    this.rulesJson = const Value.absent(),
    this.updatedAtMs = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  SmartPlaylistsCompanion.insert({
    required String id,
    required String name,
    required String rulesJson,
    required int updatedAtMs,
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       name = Value(name),
       rulesJson = Value(rulesJson),
       updatedAtMs = Value(updatedAtMs);
  static Insertable<SmartPlaylist> custom({
    Expression<String>? id,
    Expression<String>? name,
    Expression<String>? rulesJson,
    Expression<int>? updatedAtMs,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (name != null) 'name': name,
      if (rulesJson != null) 'rules_json': rulesJson,
      if (updatedAtMs != null) 'updated_at_ms': updatedAtMs,
      if (rowid != null) 'rowid': rowid,
    });
  }

  SmartPlaylistsCompanion copyWith({
    Value<String>? id,
    Value<String>? name,
    Value<String>? rulesJson,
    Value<int>? updatedAtMs,
    Value<int>? rowid,
  }) {
    return SmartPlaylistsCompanion(
      id: id ?? this.id,
      name: name ?? this.name,
      rulesJson: rulesJson ?? this.rulesJson,
      updatedAtMs: updatedAtMs ?? this.updatedAtMs,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (rulesJson.present) {
      map['rules_json'] = Variable<String>(rulesJson.value);
    }
    if (updatedAtMs.present) {
      map['updated_at_ms'] = Variable<int>(updatedAtMs.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('SmartPlaylistsCompanion(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('rulesJson: $rulesJson, ')
          ..write('updatedAtMs: $updatedAtMs, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $TrackArchiveMetaTableTable extends TrackArchiveMetaTable
    with TableInfo<$TrackArchiveMetaTableTable, TrackArchiveMetaRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $TrackArchiveMetaTableTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _trackIdMeta = const VerificationMeta(
    'trackId',
  );
  @override
  late final GeneratedColumn<String> trackId = GeneratedColumn<String>(
    'track_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _personalNoteMeta = const VerificationMeta(
    'personalNote',
  );
  @override
  late final GeneratedColumn<String> personalNote = GeneratedColumn<String>(
    'personal_note',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _goldenLineIndexMeta = const VerificationMeta(
    'goldenLineIndex',
  );
  @override
  late final GeneratedColumn<int> goldenLineIndex = GeneratedColumn<int>(
    'golden_line_index',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _lyricVideoMoodOverrideMeta =
      const VerificationMeta('lyricVideoMoodOverride');
  @override
  late final GeneratedColumn<String> lyricVideoMoodOverride =
      GeneratedColumn<String>(
        'lyric_video_mood_override',
        aliasedName,
        true,
        type: DriftSqlType.string,
        requiredDuringInsert: false,
      );
  static const VerificationMeta _updatedAtMsMeta = const VerificationMeta(
    'updatedAtMs',
  );
  @override
  late final GeneratedColumn<int> updatedAtMs = GeneratedColumn<int>(
    'updated_at_ms',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    trackId,
    personalNote,
    goldenLineIndex,
    lyricVideoMoodOverride,
    updatedAtMs,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'track_archive_meta';
  @override
  VerificationContext validateIntegrity(
    Insertable<TrackArchiveMetaRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('track_id')) {
      context.handle(
        _trackIdMeta,
        trackId.isAcceptableOrUnknown(data['track_id']!, _trackIdMeta),
      );
    } else if (isInserting) {
      context.missing(_trackIdMeta);
    }
    if (data.containsKey('personal_note')) {
      context.handle(
        _personalNoteMeta,
        personalNote.isAcceptableOrUnknown(
          data['personal_note']!,
          _personalNoteMeta,
        ),
      );
    }
    if (data.containsKey('golden_line_index')) {
      context.handle(
        _goldenLineIndexMeta,
        goldenLineIndex.isAcceptableOrUnknown(
          data['golden_line_index']!,
          _goldenLineIndexMeta,
        ),
      );
    }
    if (data.containsKey('lyric_video_mood_override')) {
      context.handle(
        _lyricVideoMoodOverrideMeta,
        lyricVideoMoodOverride.isAcceptableOrUnknown(
          data['lyric_video_mood_override']!,
          _lyricVideoMoodOverrideMeta,
        ),
      );
    }
    if (data.containsKey('updated_at_ms')) {
      context.handle(
        _updatedAtMsMeta,
        updatedAtMs.isAcceptableOrUnknown(
          data['updated_at_ms']!,
          _updatedAtMsMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_updatedAtMsMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {trackId};
  @override
  TrackArchiveMetaRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return TrackArchiveMetaRow(
      trackId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}track_id'],
      )!,
      personalNote: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}personal_note'],
      ),
      goldenLineIndex: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}golden_line_index'],
      ),
      lyricVideoMoodOverride: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}lyric_video_mood_override'],
      ),
      updatedAtMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}updated_at_ms'],
      )!,
    );
  }

  @override
  $TrackArchiveMetaTableTable createAlias(String alias) {
    return $TrackArchiveMetaTableTable(attachedDatabase, alias);
  }
}

class TrackArchiveMetaRow extends DataClass
    implements Insertable<TrackArchiveMetaRow> {
  final String trackId;
  final String? personalNote;
  final int? goldenLineIndex;
  final String? lyricVideoMoodOverride;
  final int updatedAtMs;
  const TrackArchiveMetaRow({
    required this.trackId,
    this.personalNote,
    this.goldenLineIndex,
    this.lyricVideoMoodOverride,
    required this.updatedAtMs,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['track_id'] = Variable<String>(trackId);
    if (!nullToAbsent || personalNote != null) {
      map['personal_note'] = Variable<String>(personalNote);
    }
    if (!nullToAbsent || goldenLineIndex != null) {
      map['golden_line_index'] = Variable<int>(goldenLineIndex);
    }
    if (!nullToAbsent || lyricVideoMoodOverride != null) {
      map['lyric_video_mood_override'] = Variable<String>(
        lyricVideoMoodOverride,
      );
    }
    map['updated_at_ms'] = Variable<int>(updatedAtMs);
    return map;
  }

  TrackArchiveMetaTableCompanion toCompanion(bool nullToAbsent) {
    return TrackArchiveMetaTableCompanion(
      trackId: Value(trackId),
      personalNote: personalNote == null && nullToAbsent
          ? const Value.absent()
          : Value(personalNote),
      goldenLineIndex: goldenLineIndex == null && nullToAbsent
          ? const Value.absent()
          : Value(goldenLineIndex),
      lyricVideoMoodOverride: lyricVideoMoodOverride == null && nullToAbsent
          ? const Value.absent()
          : Value(lyricVideoMoodOverride),
      updatedAtMs: Value(updatedAtMs),
    );
  }

  factory TrackArchiveMetaRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return TrackArchiveMetaRow(
      trackId: serializer.fromJson<String>(json['trackId']),
      personalNote: serializer.fromJson<String?>(json['personalNote']),
      goldenLineIndex: serializer.fromJson<int?>(json['goldenLineIndex']),
      lyricVideoMoodOverride: serializer.fromJson<String?>(
        json['lyricVideoMoodOverride'],
      ),
      updatedAtMs: serializer.fromJson<int>(json['updatedAtMs']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'trackId': serializer.toJson<String>(trackId),
      'personalNote': serializer.toJson<String?>(personalNote),
      'goldenLineIndex': serializer.toJson<int?>(goldenLineIndex),
      'lyricVideoMoodOverride': serializer.toJson<String?>(
        lyricVideoMoodOverride,
      ),
      'updatedAtMs': serializer.toJson<int>(updatedAtMs),
    };
  }

  TrackArchiveMetaRow copyWith({
    String? trackId,
    Value<String?> personalNote = const Value.absent(),
    Value<int?> goldenLineIndex = const Value.absent(),
    Value<String?> lyricVideoMoodOverride = const Value.absent(),
    int? updatedAtMs,
  }) => TrackArchiveMetaRow(
    trackId: trackId ?? this.trackId,
    personalNote: personalNote.present ? personalNote.value : this.personalNote,
    goldenLineIndex: goldenLineIndex.present
        ? goldenLineIndex.value
        : this.goldenLineIndex,
    lyricVideoMoodOverride: lyricVideoMoodOverride.present
        ? lyricVideoMoodOverride.value
        : this.lyricVideoMoodOverride,
    updatedAtMs: updatedAtMs ?? this.updatedAtMs,
  );
  TrackArchiveMetaRow copyWithCompanion(TrackArchiveMetaTableCompanion data) {
    return TrackArchiveMetaRow(
      trackId: data.trackId.present ? data.trackId.value : this.trackId,
      personalNote: data.personalNote.present
          ? data.personalNote.value
          : this.personalNote,
      goldenLineIndex: data.goldenLineIndex.present
          ? data.goldenLineIndex.value
          : this.goldenLineIndex,
      lyricVideoMoodOverride: data.lyricVideoMoodOverride.present
          ? data.lyricVideoMoodOverride.value
          : this.lyricVideoMoodOverride,
      updatedAtMs: data.updatedAtMs.present
          ? data.updatedAtMs.value
          : this.updatedAtMs,
    );
  }

  @override
  String toString() {
    return (StringBuffer('TrackArchiveMetaRow(')
          ..write('trackId: $trackId, ')
          ..write('personalNote: $personalNote, ')
          ..write('goldenLineIndex: $goldenLineIndex, ')
          ..write('lyricVideoMoodOverride: $lyricVideoMoodOverride, ')
          ..write('updatedAtMs: $updatedAtMs')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    trackId,
    personalNote,
    goldenLineIndex,
    lyricVideoMoodOverride,
    updatedAtMs,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is TrackArchiveMetaRow &&
          other.trackId == this.trackId &&
          other.personalNote == this.personalNote &&
          other.goldenLineIndex == this.goldenLineIndex &&
          other.lyricVideoMoodOverride == this.lyricVideoMoodOverride &&
          other.updatedAtMs == this.updatedAtMs);
}

class TrackArchiveMetaTableCompanion
    extends UpdateCompanion<TrackArchiveMetaRow> {
  final Value<String> trackId;
  final Value<String?> personalNote;
  final Value<int?> goldenLineIndex;
  final Value<String?> lyricVideoMoodOverride;
  final Value<int> updatedAtMs;
  final Value<int> rowid;
  const TrackArchiveMetaTableCompanion({
    this.trackId = const Value.absent(),
    this.personalNote = const Value.absent(),
    this.goldenLineIndex = const Value.absent(),
    this.lyricVideoMoodOverride = const Value.absent(),
    this.updatedAtMs = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  TrackArchiveMetaTableCompanion.insert({
    required String trackId,
    this.personalNote = const Value.absent(),
    this.goldenLineIndex = const Value.absent(),
    this.lyricVideoMoodOverride = const Value.absent(),
    required int updatedAtMs,
    this.rowid = const Value.absent(),
  }) : trackId = Value(trackId),
       updatedAtMs = Value(updatedAtMs);
  static Insertable<TrackArchiveMetaRow> custom({
    Expression<String>? trackId,
    Expression<String>? personalNote,
    Expression<int>? goldenLineIndex,
    Expression<String>? lyricVideoMoodOverride,
    Expression<int>? updatedAtMs,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (trackId != null) 'track_id': trackId,
      if (personalNote != null) 'personal_note': personalNote,
      if (goldenLineIndex != null) 'golden_line_index': goldenLineIndex,
      if (lyricVideoMoodOverride != null)
        'lyric_video_mood_override': lyricVideoMoodOverride,
      if (updatedAtMs != null) 'updated_at_ms': updatedAtMs,
      if (rowid != null) 'rowid': rowid,
    });
  }

  TrackArchiveMetaTableCompanion copyWith({
    Value<String>? trackId,
    Value<String?>? personalNote,
    Value<int?>? goldenLineIndex,
    Value<String?>? lyricVideoMoodOverride,
    Value<int>? updatedAtMs,
    Value<int>? rowid,
  }) {
    return TrackArchiveMetaTableCompanion(
      trackId: trackId ?? this.trackId,
      personalNote: personalNote ?? this.personalNote,
      goldenLineIndex: goldenLineIndex ?? this.goldenLineIndex,
      lyricVideoMoodOverride:
          lyricVideoMoodOverride ?? this.lyricVideoMoodOverride,
      updatedAtMs: updatedAtMs ?? this.updatedAtMs,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (trackId.present) {
      map['track_id'] = Variable<String>(trackId.value);
    }
    if (personalNote.present) {
      map['personal_note'] = Variable<String>(personalNote.value);
    }
    if (goldenLineIndex.present) {
      map['golden_line_index'] = Variable<int>(goldenLineIndex.value);
    }
    if (lyricVideoMoodOverride.present) {
      map['lyric_video_mood_override'] = Variable<String>(
        lyricVideoMoodOverride.value,
      );
    }
    if (updatedAtMs.present) {
      map['updated_at_ms'] = Variable<int>(updatedAtMs.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('TrackArchiveMetaTableCompanion(')
          ..write('trackId: $trackId, ')
          ..write('personalNote: $personalNote, ')
          ..write('goldenLineIndex: $goldenLineIndex, ')
          ..write('lyricVideoMoodOverride: $lyricVideoMoodOverride, ')
          ..write('updatedAtMs: $updatedAtMs, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

abstract class _$AppDatabase extends GeneratedDatabase {
  _$AppDatabase(QueryExecutor e) : super(e);
  $AppDatabaseManager get managers => $AppDatabaseManager(this);
  late final $TracksTable tracks = $TracksTable(this);
  late final $QueueEntriesTable queueEntries = $QueueEntriesTable(this);
  late final $PlaybackSessionsTable playbackSessions = $PlaybackSessionsTable(
    this,
  );
  late final $LyricsCacheTable lyricsCache = $LyricsCacheTable(this);
  late final $ScrobbleOutboxTable scrobbleOutbox = $ScrobbleOutboxTable(this);
  late final $TrackEmbeddingsTable trackEmbeddings = $TrackEmbeddingsTable(
    this,
  );
  late final $PlaylistsTable playlists = $PlaylistsTable(this);
  late final $PlaylistEntriesTable playlistEntries = $PlaylistEntriesTable(
    this,
  );
  late final $InteractionEventsTable interactionEvents =
      $InteractionEventsTable(this);
  late final $AiModelStateTable aiModelState = $AiModelStateTable(this);
  late final $DeviceDspProfilesTable deviceDspProfiles =
      $DeviceDspProfilesTable(this);
  late final $LayoutConfigsTable layoutConfigs = $LayoutConfigsTable(this);
  late final $InstalledPluginsTable installedPlugins = $InstalledPluginsTable(
    this,
  );
  late final $PluginRepositoriesTable pluginRepositories =
      $PluginRepositoriesTable(this);
  late final $SmartPlaylistsTable smartPlaylists = $SmartPlaylistsTable(this);
  late final $TrackArchiveMetaTableTable trackArchiveMetaTable =
      $TrackArchiveMetaTableTable(this);
  @override
  Iterable<TableInfo<Table, Object?>> get allTables =>
      allSchemaEntities.whereType<TableInfo<Table, Object?>>();
  @override
  List<DatabaseSchemaEntity> get allSchemaEntities => [
    tracks,
    queueEntries,
    playbackSessions,
    lyricsCache,
    scrobbleOutbox,
    trackEmbeddings,
    playlists,
    playlistEntries,
    interactionEvents,
    aiModelState,
    deviceDspProfiles,
    layoutConfigs,
    installedPlugins,
    pluginRepositories,
    smartPlaylists,
    trackArchiveMetaTable,
  ];
  @override
  StreamQueryUpdateRules get streamUpdateRules => const StreamQueryUpdateRules([
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'tracks',
        limitUpdateKind: UpdateKind.delete,
      ),
      result: [TableUpdate('queue_entries', kind: UpdateKind.delete)],
    ),
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'playlists',
        limitUpdateKind: UpdateKind.delete,
      ),
      result: [TableUpdate('playlist_entries', kind: UpdateKind.delete)],
    ),
  ]);
}

typedef $$TracksTableCreateCompanionBuilder = TracksCompanion Function({
  required String id,
  Value<String> sourceId,
  Value<String?> uri,
  required String title,
  Value<String> artist,
  Value<String?> album,
  Value<String?> composer,
  Value<int> durationMs,
  Value<int?> mtimeMs,
  Value<int?> byteSize,
  Value<String?> audioHash,
  Value<Uint8List?> waveformPeaks,
  Value<String?> lyricsText,
  Value<String?> artworkUri,
  Value<String?> thumbnailUri,
  Value<int?> dominantColor,
  Value<int?> secondaryColor,
  Value<String?> genre,
  Value<int?> year,
  Value<int?> trackNumber,
  Value<int?> discNumber,
  Value<int?> bitrate,
  Value<int?> sampleRate,
  Value<String?> format,
  Value<String> sortKey,
  Value<bool> isExplicit,
  Value<int> addedAtMs,
  Value<int> rowid,
});
typedef $$TracksTableUpdateCompanionBuilder = TracksCompanion Function({
  Value<String> id,
  Value<String> sourceId,
  Value<String?> uri,
  Value<String> title,
  Value<String> artist,
  Value<String?> album,
  Value<String?> composer,
  Value<int> durationMs,
  Value<int?> mtimeMs,
  Value<int?> byteSize,
  Value<String?> audioHash,
  Value<Uint8List?> waveformPeaks,
  Value<String?> lyricsText,
  Value<String?> artworkUri,
  Value<String?> thumbnailUri,
  Value<int?> dominantColor,
  Value<int?> secondaryColor,
  Value<String?> genre,
  Value<int?> year,
  Value<int?> trackNumber,
  Value<int?> discNumber,
  Value<int?> bitrate,
  Value<int?> sampleRate,
  Value<String?> format,
  Value<String> sortKey,
  Value<bool> isExplicit,
  Value<int> addedAtMs,
  Value<int> rowid,
});

final class $$TracksTableReferences
    extends BaseReferences<_$AppDatabase, $TracksTable, TrackRow> {
  $$TracksTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static MultiTypedResultKey<$QueueEntriesTable, List<QueueEntryRow>>
  _queueEntriesRefsTable(_$AppDatabase db) => MultiTypedResultKey.fromTable(
    db.queueEntries,
    aliasName: $_aliasNameGenerator(db.tracks.id, db.queueEntries.trackId),
  );

  $$QueueEntriesTableProcessedTableManager get queueEntriesRefs {
    final manager = $$QueueEntriesTableTableManager(
      $_db,
      $_db.queueEntries,
    ).filter((f) => f.trackId.id.sqlEquals($_itemColumn<String>('id')!));

    final cache = $_typedResult.readTableOrNull(_queueEntriesRefsTable($_db));
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }
}

class $$TracksTableFilterComposer
    extends Composer<_$AppDatabase, $TracksTable> {
  $$TracksTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get sourceId => $composableBuilder(
    column: $table.sourceId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get uri => $composableBuilder(
    column: $table.uri,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get title => $composableBuilder(
    column: $table.title,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get artist => $composableBuilder(
    column: $table.artist,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get album => $composableBuilder(
    column: $table.album,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get composer => $composableBuilder(
    column: $table.composer,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get durationMs => $composableBuilder(
    column: $table.durationMs,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get mtimeMs => $composableBuilder(
    column: $table.mtimeMs,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get byteSize => $composableBuilder(
    column: $table.byteSize,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get audioHash => $composableBuilder(
    column: $table.audioHash,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<Uint8List> get waveformPeaks => $composableBuilder(
    column: $table.waveformPeaks,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get lyricsText => $composableBuilder(
    column: $table.lyricsText,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get artworkUri => $composableBuilder(
    column: $table.artworkUri,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get thumbnailUri => $composableBuilder(
    column: $table.thumbnailUri,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get dominantColor => $composableBuilder(
    column: $table.dominantColor,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get secondaryColor => $composableBuilder(
    column: $table.secondaryColor,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get genre => $composableBuilder(
    column: $table.genre,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get year => $composableBuilder(
    column: $table.year,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get trackNumber => $composableBuilder(
    column: $table.trackNumber,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get discNumber => $composableBuilder(
    column: $table.discNumber,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get bitrate => $composableBuilder(
    column: $table.bitrate,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get sampleRate => $composableBuilder(
    column: $table.sampleRate,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get format => $composableBuilder(
    column: $table.format,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get sortKey => $composableBuilder(
    column: $table.sortKey,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get isExplicit => $composableBuilder(
    column: $table.isExplicit,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get addedAtMs => $composableBuilder(
    column: $table.addedAtMs,
    builder: (column) => ColumnFilters(column),
  );

  Expression<bool> queueEntriesRefs(
    Expression<bool> Function($$QueueEntriesTableFilterComposer f) f,
  ) {
    final $$QueueEntriesTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.queueEntries,
      getReferencedColumn: (t) => t.trackId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$QueueEntriesTableFilterComposer(
            $db: $db,
            $table: $db.queueEntries,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$TracksTableOrderingComposer
    extends Composer<_$AppDatabase, $TracksTable> {
  $$TracksTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get sourceId => $composableBuilder(
    column: $table.sourceId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get uri => $composableBuilder(
    column: $table.uri,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get title => $composableBuilder(
    column: $table.title,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get artist => $composableBuilder(
    column: $table.artist,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get album => $composableBuilder(
    column: $table.album,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get composer => $composableBuilder(
    column: $table.composer,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get durationMs => $composableBuilder(
    column: $table.durationMs,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get mtimeMs => $composableBuilder(
    column: $table.mtimeMs,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get byteSize => $composableBuilder(
    column: $table.byteSize,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get audioHash => $composableBuilder(
    column: $table.audioHash,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<Uint8List> get waveformPeaks => $composableBuilder(
    column: $table.waveformPeaks,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get lyricsText => $composableBuilder(
    column: $table.lyricsText,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get artworkUri => $composableBuilder(
    column: $table.artworkUri,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get thumbnailUri => $composableBuilder(
    column: $table.thumbnailUri,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get dominantColor => $composableBuilder(
    column: $table.dominantColor,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get secondaryColor => $composableBuilder(
    column: $table.secondaryColor,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get genre => $composableBuilder(
    column: $table.genre,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get year => $composableBuilder(
    column: $table.year,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get trackNumber => $composableBuilder(
    column: $table.trackNumber,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get discNumber => $composableBuilder(
    column: $table.discNumber,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get bitrate => $composableBuilder(
    column: $table.bitrate,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get sampleRate => $composableBuilder(
    column: $table.sampleRate,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get format => $composableBuilder(
    column: $table.format,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get sortKey => $composableBuilder(
    column: $table.sortKey,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get isExplicit => $composableBuilder(
    column: $table.isExplicit,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get addedAtMs => $composableBuilder(
    column: $table.addedAtMs,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$TracksTableAnnotationComposer
    extends Composer<_$AppDatabase, $TracksTable> {
  $$TracksTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get sourceId =>
      $composableBuilder(column: $table.sourceId, builder: (column) => column);

  GeneratedColumn<String> get uri =>
      $composableBuilder(column: $table.uri, builder: (column) => column);

  GeneratedColumn<String> get title =>
      $composableBuilder(column: $table.title, builder: (column) => column);

  GeneratedColumn<String> get artist =>
      $composableBuilder(column: $table.artist, builder: (column) => column);

  GeneratedColumn<String> get album =>
      $composableBuilder(column: $table.album, builder: (column) => column);

  GeneratedColumn<String> get composer =>
      $composableBuilder(column: $table.composer, builder: (column) => column);

  GeneratedColumn<int> get durationMs => $composableBuilder(
    column: $table.durationMs,
    builder: (column) => column,
  );

  GeneratedColumn<int> get mtimeMs =>
      $composableBuilder(column: $table.mtimeMs, builder: (column) => column);

  GeneratedColumn<int> get byteSize =>
      $composableBuilder(column: $table.byteSize, builder: (column) => column);

  GeneratedColumn<String> get audioHash =>
      $composableBuilder(column: $table.audioHash, builder: (column) => column);

  GeneratedColumn<Uint8List> get waveformPeaks => $composableBuilder(
    column: $table.waveformPeaks,
    builder: (column) => column,
  );

  GeneratedColumn<String> get lyricsText => $composableBuilder(
    column: $table.lyricsText,
    builder: (column) => column,
  );

  GeneratedColumn<String> get artworkUri => $composableBuilder(
    column: $table.artworkUri,
    builder: (column) => column,
  );

  GeneratedColumn<String> get thumbnailUri => $composableBuilder(
    column: $table.thumbnailUri,
    builder: (column) => column,
  );

  GeneratedColumn<int> get dominantColor => $composableBuilder(
    column: $table.dominantColor,
    builder: (column) => column,
  );

  GeneratedColumn<int> get secondaryColor => $composableBuilder(
    column: $table.secondaryColor,
    builder: (column) => column,
  );

  GeneratedColumn<String> get genre =>
      $composableBuilder(column: $table.genre, builder: (column) => column);

  GeneratedColumn<int> get year =>
      $composableBuilder(column: $table.year, builder: (column) => column);

  GeneratedColumn<int> get trackNumber => $composableBuilder(
    column: $table.trackNumber,
    builder: (column) => column,
  );

  GeneratedColumn<int> get discNumber => $composableBuilder(
    column: $table.discNumber,
    builder: (column) => column,
  );

  GeneratedColumn<int> get bitrate =>
      $composableBuilder(column: $table.bitrate, builder: (column) => column);

  GeneratedColumn<int> get sampleRate => $composableBuilder(
    column: $table.sampleRate,
    builder: (column) => column,
  );

  GeneratedColumn<String> get format =>
      $composableBuilder(column: $table.format, builder: (column) => column);

  GeneratedColumn<String> get sortKey =>
      $composableBuilder(column: $table.sortKey, builder: (column) => column);

  GeneratedColumn<bool> get isExplicit => $composableBuilder(
    column: $table.isExplicit,
    builder: (column) => column,
  );

  GeneratedColumn<int> get addedAtMs =>
      $composableBuilder(column: $table.addedAtMs, builder: (column) => column);

  Expression<T> queueEntriesRefs<T extends Object>(
    Expression<T> Function($$QueueEntriesTableAnnotationComposer a) f,
  ) {
    final $$QueueEntriesTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.queueEntries,
      getReferencedColumn: (t) => t.trackId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$QueueEntriesTableAnnotationComposer(
            $db: $db,
            $table: $db.queueEntries,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$TracksTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $TracksTable,
          TrackRow,
          $$TracksTableFilterComposer,
          $$TracksTableOrderingComposer,
          $$TracksTableAnnotationComposer,
          $$TracksTableCreateCompanionBuilder,
          $$TracksTableUpdateCompanionBuilder,
          (TrackRow, $$TracksTableReferences),
          TrackRow,
          PrefetchHooks Function({bool queueEntriesRefs})
        > {
  $$TracksTableTableManager(_$AppDatabase db, $TracksTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$TracksTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$TracksTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$TracksTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> sourceId = const Value.absent(),
                Value<String?> uri = const Value.absent(),
                Value<String> title = const Value.absent(),
                Value<String> artist = const Value.absent(),
                Value<String?> album = const Value.absent(),
                Value<String?> composer = const Value.absent(),
                Value<int> durationMs = const Value.absent(),
                Value<int?> mtimeMs = const Value.absent(),
                Value<int?> byteSize = const Value.absent(),
                Value<String?> audioHash = const Value.absent(),
                Value<Uint8List?> waveformPeaks = const Value.absent(),
                Value<String?> lyricsText = const Value.absent(),
                Value<String?> artworkUri = const Value.absent(),
                Value<String?> thumbnailUri = const Value.absent(),
                Value<int?> dominantColor = const Value.absent(),
                Value<int?> secondaryColor = const Value.absent(),
                Value<String?> genre = const Value.absent(),
                Value<int?> year = const Value.absent(),
                Value<int?> trackNumber = const Value.absent(),
                Value<int?> discNumber = const Value.absent(),
                Value<int?> bitrate = const Value.absent(),
                Value<int?> sampleRate = const Value.absent(),
                Value<String?> format = const Value.absent(),
                Value<String> sortKey = const Value.absent(),
                Value<bool> isExplicit = const Value.absent(),
                Value<int> addedAtMs = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => TracksCompanion(
                id: id,
                sourceId: sourceId,
                uri: uri,
                title: title,
                artist: artist,
                album: album,
                composer: composer,
                durationMs: durationMs,
                mtimeMs: mtimeMs,
                byteSize: byteSize,
                audioHash: audioHash,
                waveformPeaks: waveformPeaks,
                lyricsText: lyricsText,
                artworkUri: artworkUri,
                thumbnailUri: thumbnailUri,
                dominantColor: dominantColor,
                secondaryColor: secondaryColor,
                genre: genre,
                year: year,
                trackNumber: trackNumber,
                discNumber: discNumber,
                bitrate: bitrate,
                sampleRate: sampleRate,
                format: format,
                sortKey: sortKey,
                isExplicit: isExplicit,
                addedAtMs: addedAtMs,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                Value<String> sourceId = const Value.absent(),
                Value<String?> uri = const Value.absent(),
                required String title,
                Value<String> artist = const Value.absent(),
                Value<String?> album = const Value.absent(),
                Value<String?> composer = const Value.absent(),
                Value<int> durationMs = const Value.absent(),
                Value<int?> mtimeMs = const Value.absent(),
                Value<int?> byteSize = const Value.absent(),
                Value<String?> audioHash = const Value.absent(),
                Value<Uint8List?> waveformPeaks = const Value.absent(),
                Value<String?> lyricsText = const Value.absent(),
                Value<String?> artworkUri = const Value.absent(),
                Value<String?> thumbnailUri = const Value.absent(),
                Value<int?> dominantColor = const Value.absent(),
                Value<int?> secondaryColor = const Value.absent(),
                Value<String?> genre = const Value.absent(),
                Value<int?> year = const Value.absent(),
                Value<int?> trackNumber = const Value.absent(),
                Value<int?> discNumber = const Value.absent(),
                Value<int?> bitrate = const Value.absent(),
                Value<int?> sampleRate = const Value.absent(),
                Value<String?> format = const Value.absent(),
                Value<String> sortKey = const Value.absent(),
                Value<bool> isExplicit = const Value.absent(),
                Value<int> addedAtMs = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => TracksCompanion.insert(
                id: id,
                sourceId: sourceId,
                uri: uri,
                title: title,
                artist: artist,
                album: album,
                composer: composer,
                durationMs: durationMs,
                mtimeMs: mtimeMs,
                byteSize: byteSize,
                audioHash: audioHash,
                waveformPeaks: waveformPeaks,
                lyricsText: lyricsText,
                artworkUri: artworkUri,
                thumbnailUri: thumbnailUri,
                dominantColor: dominantColor,
                secondaryColor: secondaryColor,
                genre: genre,
                year: year,
                trackNumber: trackNumber,
                discNumber: discNumber,
                bitrate: bitrate,
                sampleRate: sampleRate,
                format: format,
                sortKey: sortKey,
                isExplicit: isExplicit,
                addedAtMs: addedAtMs,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) =>
                    (e.readTable(table), $$TracksTableReferences(db, table, e)),
              )
              .toList(),
          prefetchHooksCallback: ({queueEntriesRefs = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [if (queueEntriesRefs) db.queueEntries],
              addJoins: null,
              getPrefetchedDataCallback: (items) async {
                return [
                  if (queueEntriesRefs)
                    await $_getPrefetchedData<
                      TrackRow,
                      $TracksTable,
                      QueueEntryRow
                    >(
                      currentTable: table,
                      referencedTable: $$TracksTableReferences
                          ._queueEntriesRefsTable(db),
                      managerFromTypedResult: (p0) => $$TracksTableReferences(
                        db,
                        table,
                        p0,
                      ).queueEntriesRefs,
                      referencedItemsForCurrentItem: (item, referencedItems) =>
                          referencedItems.where((e) => e.trackId == item.id),
                      typedResults: items,
                    ),
                ];
              },
            );
          },
        ),
      );
}

typedef $$TracksTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $TracksTable,
      TrackRow,
      $$TracksTableFilterComposer,
      $$TracksTableOrderingComposer,
      $$TracksTableAnnotationComposer,
      $$TracksTableCreateCompanionBuilder,
      $$TracksTableUpdateCompanionBuilder,
      (TrackRow, $$TracksTableReferences),
      TrackRow,
      PrefetchHooks Function({bool queueEntriesRefs})
    >;
typedef $$QueueEntriesTableCreateCompanionBuilder =
    QueueEntriesCompanion Function({
      Value<int> positionIndex,
      required String trackId,
    });
typedef $$QueueEntriesTableUpdateCompanionBuilder =
    QueueEntriesCompanion Function({
      Value<int> positionIndex,
      Value<String> trackId,
    });

final class $$QueueEntriesTableReferences
    extends BaseReferences<_$AppDatabase, $QueueEntriesTable, QueueEntryRow> {
  $$QueueEntriesTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static $TracksTable _trackIdTable(_$AppDatabase db) => db.tracks.createAlias(
    $_aliasNameGenerator(db.queueEntries.trackId, db.tracks.id),
  );

  $$TracksTableProcessedTableManager get trackId {
    final $_column = $_itemColumn<String>('track_id')!;

    final manager = $$TracksTableTableManager(
      $_db,
      $_db.tracks,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_trackIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }
}

class $$QueueEntriesTableFilterComposer
    extends Composer<_$AppDatabase, $QueueEntriesTable> {
  $$QueueEntriesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get positionIndex => $composableBuilder(
    column: $table.positionIndex,
    builder: (column) => ColumnFilters(column),
  );

  $$TracksTableFilterComposer get trackId {
    final $$TracksTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.trackId,
      referencedTable: $db.tracks,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$TracksTableFilterComposer(
            $db: $db,
            $table: $db.tracks,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$QueueEntriesTableOrderingComposer
    extends Composer<_$AppDatabase, $QueueEntriesTable> {
  $$QueueEntriesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get positionIndex => $composableBuilder(
    column: $table.positionIndex,
    builder: (column) => ColumnOrderings(column),
  );

  $$TracksTableOrderingComposer get trackId {
    final $$TracksTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.trackId,
      referencedTable: $db.tracks,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$TracksTableOrderingComposer(
            $db: $db,
            $table: $db.tracks,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$QueueEntriesTableAnnotationComposer
    extends Composer<_$AppDatabase, $QueueEntriesTable> {
  $$QueueEntriesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get positionIndex => $composableBuilder(
    column: $table.positionIndex,
    builder: (column) => column,
  );

  $$TracksTableAnnotationComposer get trackId {
    final $$TracksTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.trackId,
      referencedTable: $db.tracks,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$TracksTableAnnotationComposer(
            $db: $db,
            $table: $db.tracks,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$QueueEntriesTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $QueueEntriesTable,
          QueueEntryRow,
          $$QueueEntriesTableFilterComposer,
          $$QueueEntriesTableOrderingComposer,
          $$QueueEntriesTableAnnotationComposer,
          $$QueueEntriesTableCreateCompanionBuilder,
          $$QueueEntriesTableUpdateCompanionBuilder,
          (QueueEntryRow, $$QueueEntriesTableReferences),
          QueueEntryRow,
          PrefetchHooks Function({bool trackId})
        > {
  $$QueueEntriesTableTableManager(_$AppDatabase db, $QueueEntriesTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$QueueEntriesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$QueueEntriesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$QueueEntriesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> positionIndex = const Value.absent(),
                Value<String> trackId = const Value.absent(),
              }) => QueueEntriesCompanion(
                positionIndex: positionIndex,
                trackId: trackId,
              ),
          createCompanionCallback:
              ({
                Value<int> positionIndex = const Value.absent(),
                required String trackId,
              }) => QueueEntriesCompanion.insert(
                positionIndex: positionIndex,
                trackId: trackId,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable(table),
                  $$QueueEntriesTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({trackId = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [],
              addJoins:
                  <
                    T extends TableManagerState<
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic
                    >
                  >(state) {
                    if (trackId) {
                      state = state.withJoin(
                        currentTable: table,
                        currentColumn: table.trackId,
                        referencedTable: $$QueueEntriesTableReferences
                            ._trackIdTable(db),
                        referencedColumn: $$QueueEntriesTableReferences
                            ._trackIdTable(db)
                            .id,
                      ) as T;
                    }

                    return state;
                  },
              getPrefetchedDataCallback: (items) async {
                return [];
              },
            );
          },
        ),
      );
}

typedef $$QueueEntriesTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $QueueEntriesTable,
      QueueEntryRow,
      $$QueueEntriesTableFilterComposer,
      $$QueueEntriesTableOrderingComposer,
      $$QueueEntriesTableAnnotationComposer,
      $$QueueEntriesTableCreateCompanionBuilder,
      $$QueueEntriesTableUpdateCompanionBuilder,
      (QueueEntryRow, $$QueueEntriesTableReferences),
      QueueEntryRow,
      PrefetchHooks Function({bool trackId})
    >;
typedef $$PlaybackSessionsTableCreateCompanionBuilder =
    PlaybackSessionsCompanion Function({
      Value<int> singletonId,
      Value<int> activeIndex,
      Value<int> positionMs,
      Value<bool> shuffleEnabled,
      required RepeatMode repeatMode,
      required int updatedAtMs,
    });
typedef $$PlaybackSessionsTableUpdateCompanionBuilder =
    PlaybackSessionsCompanion Function({
      Value<int> singletonId,
      Value<int> activeIndex,
      Value<int> positionMs,
      Value<bool> shuffleEnabled,
      Value<RepeatMode> repeatMode,
      Value<int> updatedAtMs,
    });

class $$PlaybackSessionsTableFilterComposer
    extends Composer<_$AppDatabase, $PlaybackSessionsTable> {
  $$PlaybackSessionsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get singletonId => $composableBuilder(
    column: $table.singletonId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get activeIndex => $composableBuilder(
    column: $table.activeIndex,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get positionMs => $composableBuilder(
    column: $table.positionMs,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get shuffleEnabled => $composableBuilder(
    column: $table.shuffleEnabled,
    builder: (column) => ColumnFilters(column),
  );

  ColumnWithTypeConverterFilters<RepeatMode, RepeatMode, int> get repeatMode =>
      $composableBuilder(
        column: $table.repeatMode,
        builder: (column) => ColumnWithTypeConverterFilters(column),
      );

  ColumnFilters<int> get updatedAtMs => $composableBuilder(
    column: $table.updatedAtMs,
    builder: (column) => ColumnFilters(column),
  );
}

class $$PlaybackSessionsTableOrderingComposer
    extends Composer<_$AppDatabase, $PlaybackSessionsTable> {
  $$PlaybackSessionsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get singletonId => $composableBuilder(
    column: $table.singletonId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get activeIndex => $composableBuilder(
    column: $table.activeIndex,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get positionMs => $composableBuilder(
    column: $table.positionMs,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get shuffleEnabled => $composableBuilder(
    column: $table.shuffleEnabled,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get repeatMode => $composableBuilder(
    column: $table.repeatMode,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get updatedAtMs => $composableBuilder(
    column: $table.updatedAtMs,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$PlaybackSessionsTableAnnotationComposer
    extends Composer<_$AppDatabase, $PlaybackSessionsTable> {
  $$PlaybackSessionsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get singletonId => $composableBuilder(
    column: $table.singletonId,
    builder: (column) => column,
  );

  GeneratedColumn<int> get activeIndex => $composableBuilder(
    column: $table.activeIndex,
    builder: (column) => column,
  );

  GeneratedColumn<int> get positionMs => $composableBuilder(
    column: $table.positionMs,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get shuffleEnabled => $composableBuilder(
    column: $table.shuffleEnabled,
    builder: (column) => column,
  );

  GeneratedColumnWithTypeConverter<RepeatMode, int> get repeatMode =>
      $composableBuilder(
        column: $table.repeatMode,
        builder: (column) => column,
      );

  GeneratedColumn<int> get updatedAtMs => $composableBuilder(
    column: $table.updatedAtMs,
    builder: (column) => column,
  );
}

class $$PlaybackSessionsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $PlaybackSessionsTable,
          PlaybackSessionRow,
          $$PlaybackSessionsTableFilterComposer,
          $$PlaybackSessionsTableOrderingComposer,
          $$PlaybackSessionsTableAnnotationComposer,
          $$PlaybackSessionsTableCreateCompanionBuilder,
          $$PlaybackSessionsTableUpdateCompanionBuilder,
          (
            PlaybackSessionRow,
            BaseReferences<
              _$AppDatabase,
              $PlaybackSessionsTable,
              PlaybackSessionRow
            >,
          ),
          PlaybackSessionRow,
          PrefetchHooks Function()
        > {
  $$PlaybackSessionsTableTableManager(
    _$AppDatabase db,
    $PlaybackSessionsTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$PlaybackSessionsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$PlaybackSessionsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$PlaybackSessionsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> singletonId = const Value.absent(),
                Value<int> activeIndex = const Value.absent(),
                Value<int> positionMs = const Value.absent(),
                Value<bool> shuffleEnabled = const Value.absent(),
                Value<RepeatMode> repeatMode = const Value.absent(),
                Value<int> updatedAtMs = const Value.absent(),
              }) => PlaybackSessionsCompanion(
                singletonId: singletonId,
                activeIndex: activeIndex,
                positionMs: positionMs,
                shuffleEnabled: shuffleEnabled,
                repeatMode: repeatMode,
                updatedAtMs: updatedAtMs,
              ),
          createCompanionCallback:
              ({
                Value<int> singletonId = const Value.absent(),
                Value<int> activeIndex = const Value.absent(),
                Value<int> positionMs = const Value.absent(),
                Value<bool> shuffleEnabled = const Value.absent(),
                required RepeatMode repeatMode,
                required int updatedAtMs,
              }) => PlaybackSessionsCompanion.insert(
                singletonId: singletonId,
                activeIndex: activeIndex,
                positionMs: positionMs,
                shuffleEnabled: shuffleEnabled,
                repeatMode: repeatMode,
                updatedAtMs: updatedAtMs,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$PlaybackSessionsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $PlaybackSessionsTable,
      PlaybackSessionRow,
      $$PlaybackSessionsTableFilterComposer,
      $$PlaybackSessionsTableOrderingComposer,
      $$PlaybackSessionsTableAnnotationComposer,
      $$PlaybackSessionsTableCreateCompanionBuilder,
      $$PlaybackSessionsTableUpdateCompanionBuilder,
      (
        PlaybackSessionRow,
        BaseReferences<
          _$AppDatabase,
          $PlaybackSessionsTable,
          PlaybackSessionRow
        >,
      ),
      PlaybackSessionRow,
      PrefetchHooks Function()
    >;
typedef $$LyricsCacheTableCreateCompanionBuilder =
    LyricsCacheCompanion Function({
      required String trackSignature,
      required String trackId,
      required String sourceId,
      Value<String?> payloadJson,
      Value<int?> notFoundAtMs,
      required int updatedAtMs,
      Value<int> rowid,
    });
typedef $$LyricsCacheTableUpdateCompanionBuilder =
    LyricsCacheCompanion Function({
      Value<String> trackSignature,
      Value<String> trackId,
      Value<String> sourceId,
      Value<String?> payloadJson,
      Value<int?> notFoundAtMs,
      Value<int> updatedAtMs,
      Value<int> rowid,
    });

class $$LyricsCacheTableFilterComposer
    extends Composer<_$AppDatabase, $LyricsCacheTable> {
  $$LyricsCacheTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get trackSignature => $composableBuilder(
    column: $table.trackSignature,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get trackId => $composableBuilder(
    column: $table.trackId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get sourceId => $composableBuilder(
    column: $table.sourceId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get payloadJson => $composableBuilder(
    column: $table.payloadJson,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get notFoundAtMs => $composableBuilder(
    column: $table.notFoundAtMs,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get updatedAtMs => $composableBuilder(
    column: $table.updatedAtMs,
    builder: (column) => ColumnFilters(column),
  );
}

class $$LyricsCacheTableOrderingComposer
    extends Composer<_$AppDatabase, $LyricsCacheTable> {
  $$LyricsCacheTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get trackSignature => $composableBuilder(
    column: $table.trackSignature,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get trackId => $composableBuilder(
    column: $table.trackId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get sourceId => $composableBuilder(
    column: $table.sourceId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get payloadJson => $composableBuilder(
    column: $table.payloadJson,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get notFoundAtMs => $composableBuilder(
    column: $table.notFoundAtMs,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get updatedAtMs => $composableBuilder(
    column: $table.updatedAtMs,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$LyricsCacheTableAnnotationComposer
    extends Composer<_$AppDatabase, $LyricsCacheTable> {
  $$LyricsCacheTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get trackSignature => $composableBuilder(
    column: $table.trackSignature,
    builder: (column) => column,
  );

  GeneratedColumn<String> get trackId =>
      $composableBuilder(column: $table.trackId, builder: (column) => column);

  GeneratedColumn<String> get sourceId =>
      $composableBuilder(column: $table.sourceId, builder: (column) => column);

  GeneratedColumn<String> get payloadJson => $composableBuilder(
    column: $table.payloadJson,
    builder: (column) => column,
  );

  GeneratedColumn<int> get notFoundAtMs => $composableBuilder(
    column: $table.notFoundAtMs,
    builder: (column) => column,
  );

  GeneratedColumn<int> get updatedAtMs => $composableBuilder(
    column: $table.updatedAtMs,
    builder: (column) => column,
  );
}

class $$LyricsCacheTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $LyricsCacheTable,
          LyricsCacheRow,
          $$LyricsCacheTableFilterComposer,
          $$LyricsCacheTableOrderingComposer,
          $$LyricsCacheTableAnnotationComposer,
          $$LyricsCacheTableCreateCompanionBuilder,
          $$LyricsCacheTableUpdateCompanionBuilder,
          (
            LyricsCacheRow,
            BaseReferences<_$AppDatabase, $LyricsCacheTable, LyricsCacheRow>,
          ),
          LyricsCacheRow,
          PrefetchHooks Function()
        > {
  $$LyricsCacheTableTableManager(_$AppDatabase db, $LyricsCacheTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$LyricsCacheTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$LyricsCacheTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$LyricsCacheTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> trackSignature = const Value.absent(),
                Value<String> trackId = const Value.absent(),
                Value<String> sourceId = const Value.absent(),
                Value<String?> payloadJson = const Value.absent(),
                Value<int?> notFoundAtMs = const Value.absent(),
                Value<int> updatedAtMs = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => LyricsCacheCompanion(
                trackSignature: trackSignature,
                trackId: trackId,
                sourceId: sourceId,
                payloadJson: payloadJson,
                notFoundAtMs: notFoundAtMs,
                updatedAtMs: updatedAtMs,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String trackSignature,
                required String trackId,
                required String sourceId,
                Value<String?> payloadJson = const Value.absent(),
                Value<int?> notFoundAtMs = const Value.absent(),
                required int updatedAtMs,
                Value<int> rowid = const Value.absent(),
              }) => LyricsCacheCompanion.insert(
                trackSignature: trackSignature,
                trackId: trackId,
                sourceId: sourceId,
                payloadJson: payloadJson,
                notFoundAtMs: notFoundAtMs,
                updatedAtMs: updatedAtMs,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$LyricsCacheTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $LyricsCacheTable,
      LyricsCacheRow,
      $$LyricsCacheTableFilterComposer,
      $$LyricsCacheTableOrderingComposer,
      $$LyricsCacheTableAnnotationComposer,
      $$LyricsCacheTableCreateCompanionBuilder,
      $$LyricsCacheTableUpdateCompanionBuilder,
      (
        LyricsCacheRow,
        BaseReferences<_$AppDatabase, $LyricsCacheTable, LyricsCacheRow>,
      ),
      LyricsCacheRow,
      PrefetchHooks Function()
    >;
typedef $$ScrobbleOutboxTableCreateCompanionBuilder =
    ScrobbleOutboxCompanion Function({
      Value<int> id,
      required String trackId,
      required String sourceId,
      required int playedAtMs,
      Value<int> durationMs,
      Value<String?> payloadJson,
    });
typedef $$ScrobbleOutboxTableUpdateCompanionBuilder =
    ScrobbleOutboxCompanion Function({
      Value<int> id,
      Value<String> trackId,
      Value<String> sourceId,
      Value<int> playedAtMs,
      Value<int> durationMs,
      Value<String?> payloadJson,
    });

class $$ScrobbleOutboxTableFilterComposer
    extends Composer<_$AppDatabase, $ScrobbleOutboxTable> {
  $$ScrobbleOutboxTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get trackId => $composableBuilder(
    column: $table.trackId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get sourceId => $composableBuilder(
    column: $table.sourceId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get playedAtMs => $composableBuilder(
    column: $table.playedAtMs,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get durationMs => $composableBuilder(
    column: $table.durationMs,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get payloadJson => $composableBuilder(
    column: $table.payloadJson,
    builder: (column) => ColumnFilters(column),
  );
}

class $$ScrobbleOutboxTableOrderingComposer
    extends Composer<_$AppDatabase, $ScrobbleOutboxTable> {
  $$ScrobbleOutboxTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get trackId => $composableBuilder(
    column: $table.trackId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get sourceId => $composableBuilder(
    column: $table.sourceId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get playedAtMs => $composableBuilder(
    column: $table.playedAtMs,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get durationMs => $composableBuilder(
    column: $table.durationMs,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get payloadJson => $composableBuilder(
    column: $table.payloadJson,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$ScrobbleOutboxTableAnnotationComposer
    extends Composer<_$AppDatabase, $ScrobbleOutboxTable> {
  $$ScrobbleOutboxTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get trackId =>
      $composableBuilder(column: $table.trackId, builder: (column) => column);

  GeneratedColumn<String> get sourceId =>
      $composableBuilder(column: $table.sourceId, builder: (column) => column);

  GeneratedColumn<int> get playedAtMs => $composableBuilder(
    column: $table.playedAtMs,
    builder: (column) => column,
  );

  GeneratedColumn<int> get durationMs => $composableBuilder(
    column: $table.durationMs,
    builder: (column) => column,
  );

  GeneratedColumn<String> get payloadJson => $composableBuilder(
    column: $table.payloadJson,
    builder: (column) => column,
  );
}

class $$ScrobbleOutboxTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $ScrobbleOutboxTable,
          ScrobbleRow,
          $$ScrobbleOutboxTableFilterComposer,
          $$ScrobbleOutboxTableOrderingComposer,
          $$ScrobbleOutboxTableAnnotationComposer,
          $$ScrobbleOutboxTableCreateCompanionBuilder,
          $$ScrobbleOutboxTableUpdateCompanionBuilder,
          (
            ScrobbleRow,
            BaseReferences<_$AppDatabase, $ScrobbleOutboxTable, ScrobbleRow>,
          ),
          ScrobbleRow,
          PrefetchHooks Function()
        > {
  $$ScrobbleOutboxTableTableManager(
    _$AppDatabase db,
    $ScrobbleOutboxTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$ScrobbleOutboxTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$ScrobbleOutboxTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$ScrobbleOutboxTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<String> trackId = const Value.absent(),
                Value<String> sourceId = const Value.absent(),
                Value<int> playedAtMs = const Value.absent(),
                Value<int> durationMs = const Value.absent(),
                Value<String?> payloadJson = const Value.absent(),
              }) => ScrobbleOutboxCompanion(
                id: id,
                trackId: trackId,
                sourceId: sourceId,
                playedAtMs: playedAtMs,
                durationMs: durationMs,
                payloadJson: payloadJson,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                required String trackId,
                required String sourceId,
                required int playedAtMs,
                Value<int> durationMs = const Value.absent(),
                Value<String?> payloadJson = const Value.absent(),
              }) => ScrobbleOutboxCompanion.insert(
                id: id,
                trackId: trackId,
                sourceId: sourceId,
                playedAtMs: playedAtMs,
                durationMs: durationMs,
                payloadJson: payloadJson,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$ScrobbleOutboxTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $ScrobbleOutboxTable,
      ScrobbleRow,
      $$ScrobbleOutboxTableFilterComposer,
      $$ScrobbleOutboxTableOrderingComposer,
      $$ScrobbleOutboxTableAnnotationComposer,
      $$ScrobbleOutboxTableCreateCompanionBuilder,
      $$ScrobbleOutboxTableUpdateCompanionBuilder,
      (
        ScrobbleRow,
        BaseReferences<_$AppDatabase, $ScrobbleOutboxTable, ScrobbleRow>,
      ),
      ScrobbleRow,
      PrefetchHooks Function()
    >;
typedef $$TrackEmbeddingsTableCreateCompanionBuilder =
    TrackEmbeddingsCompanion Function({
      required String trackId,
      required Uint8List vectorBlob,
      required String modelVersion,
      required int extractedAtMs,
      Value<int> rowid,
    });
typedef $$TrackEmbeddingsTableUpdateCompanionBuilder =
    TrackEmbeddingsCompanion Function({
      Value<String> trackId,
      Value<Uint8List> vectorBlob,
      Value<String> modelVersion,
      Value<int> extractedAtMs,
      Value<int> rowid,
    });

class $$TrackEmbeddingsTableFilterComposer
    extends Composer<_$AppDatabase, $TrackEmbeddingsTable> {
  $$TrackEmbeddingsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get trackId => $composableBuilder(
    column: $table.trackId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<Uint8List> get vectorBlob => $composableBuilder(
    column: $table.vectorBlob,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get modelVersion => $composableBuilder(
    column: $table.modelVersion,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get extractedAtMs => $composableBuilder(
    column: $table.extractedAtMs,
    builder: (column) => ColumnFilters(column),
  );
}

class $$TrackEmbeddingsTableOrderingComposer
    extends Composer<_$AppDatabase, $TrackEmbeddingsTable> {
  $$TrackEmbeddingsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get trackId => $composableBuilder(
    column: $table.trackId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<Uint8List> get vectorBlob => $composableBuilder(
    column: $table.vectorBlob,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get modelVersion => $composableBuilder(
    column: $table.modelVersion,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get extractedAtMs => $composableBuilder(
    column: $table.extractedAtMs,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$TrackEmbeddingsTableAnnotationComposer
    extends Composer<_$AppDatabase, $TrackEmbeddingsTable> {
  $$TrackEmbeddingsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get trackId =>
      $composableBuilder(column: $table.trackId, builder: (column) => column);

  GeneratedColumn<Uint8List> get vectorBlob => $composableBuilder(
    column: $table.vectorBlob,
    builder: (column) => column,
  );

  GeneratedColumn<String> get modelVersion => $composableBuilder(
    column: $table.modelVersion,
    builder: (column) => column,
  );

  GeneratedColumn<int> get extractedAtMs => $composableBuilder(
    column: $table.extractedAtMs,
    builder: (column) => column,
  );
}

class $$TrackEmbeddingsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $TrackEmbeddingsTable,
          TrackEmbeddingRow,
          $$TrackEmbeddingsTableFilterComposer,
          $$TrackEmbeddingsTableOrderingComposer,
          $$TrackEmbeddingsTableAnnotationComposer,
          $$TrackEmbeddingsTableCreateCompanionBuilder,
          $$TrackEmbeddingsTableUpdateCompanionBuilder,
          (
            TrackEmbeddingRow,
            BaseReferences<
              _$AppDatabase,
              $TrackEmbeddingsTable,
              TrackEmbeddingRow
            >,
          ),
          TrackEmbeddingRow,
          PrefetchHooks Function()
        > {
  $$TrackEmbeddingsTableTableManager(
    _$AppDatabase db,
    $TrackEmbeddingsTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$TrackEmbeddingsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$TrackEmbeddingsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$TrackEmbeddingsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> trackId = const Value.absent(),
                Value<Uint8List> vectorBlob = const Value.absent(),
                Value<String> modelVersion = const Value.absent(),
                Value<int> extractedAtMs = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => TrackEmbeddingsCompanion(
                trackId: trackId,
                vectorBlob: vectorBlob,
                modelVersion: modelVersion,
                extractedAtMs: extractedAtMs,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String trackId,
                required Uint8List vectorBlob,
                required String modelVersion,
                required int extractedAtMs,
                Value<int> rowid = const Value.absent(),
              }) => TrackEmbeddingsCompanion.insert(
                trackId: trackId,
                vectorBlob: vectorBlob,
                modelVersion: modelVersion,
                extractedAtMs: extractedAtMs,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$TrackEmbeddingsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $TrackEmbeddingsTable,
      TrackEmbeddingRow,
      $$TrackEmbeddingsTableFilterComposer,
      $$TrackEmbeddingsTableOrderingComposer,
      $$TrackEmbeddingsTableAnnotationComposer,
      $$TrackEmbeddingsTableCreateCompanionBuilder,
      $$TrackEmbeddingsTableUpdateCompanionBuilder,
      (
        TrackEmbeddingRow,
        BaseReferences<_$AppDatabase, $TrackEmbeddingsTable, TrackEmbeddingRow>,
      ),
      TrackEmbeddingRow,
      PrefetchHooks Function()
    >;
typedef $$PlaylistsTableCreateCompanionBuilder = PlaylistsCompanion Function({
  required String id,
  required String name,
  Value<int?> createdAtMs,
  Value<int?> updatedAtMs,
  Value<int> rowid,
});
typedef $$PlaylistsTableUpdateCompanionBuilder = PlaylistsCompanion Function({
  Value<String> id,
  Value<String> name,
  Value<int?> createdAtMs,
  Value<int?> updatedAtMs,
  Value<int> rowid,
});

final class $$PlaylistsTableReferences
    extends BaseReferences<_$AppDatabase, $PlaylistsTable, PlaylistRow> {
  $$PlaylistsTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static MultiTypedResultKey<$PlaylistEntriesTable, List<PlaylistEntryRow>>
  _playlistEntriesRefsTable(_$AppDatabase db) => MultiTypedResultKey.fromTable(
    db.playlistEntries,
    aliasName: $_aliasNameGenerator(
      db.playlists.id,
      db.playlistEntries.playlistId,
    ),
  );

  $$PlaylistEntriesTableProcessedTableManager get playlistEntriesRefs {
    final manager = $$PlaylistEntriesTableTableManager(
      $_db,
      $_db.playlistEntries,
    ).filter((f) => f.playlistId.id.sqlEquals($_itemColumn<String>('id')!));

    final cache = $_typedResult.readTableOrNull(
      _playlistEntriesRefsTable($_db),
    );
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }
}

class $$PlaylistsTableFilterComposer
    extends Composer<_$AppDatabase, $PlaylistsTable> {
  $$PlaylistsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get createdAtMs => $composableBuilder(
    column: $table.createdAtMs,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get updatedAtMs => $composableBuilder(
    column: $table.updatedAtMs,
    builder: (column) => ColumnFilters(column),
  );

  Expression<bool> playlistEntriesRefs(
    Expression<bool> Function($$PlaylistEntriesTableFilterComposer f) f,
  ) {
    final $$PlaylistEntriesTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.playlistEntries,
      getReferencedColumn: (t) => t.playlistId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$PlaylistEntriesTableFilterComposer(
            $db: $db,
            $table: $db.playlistEntries,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$PlaylistsTableOrderingComposer
    extends Composer<_$AppDatabase, $PlaylistsTable> {
  $$PlaylistsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get createdAtMs => $composableBuilder(
    column: $table.createdAtMs,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get updatedAtMs => $composableBuilder(
    column: $table.updatedAtMs,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$PlaylistsTableAnnotationComposer
    extends Composer<_$AppDatabase, $PlaylistsTable> {
  $$PlaylistsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<int> get createdAtMs => $composableBuilder(
    column: $table.createdAtMs,
    builder: (column) => column,
  );

  GeneratedColumn<int> get updatedAtMs => $composableBuilder(
    column: $table.updatedAtMs,
    builder: (column) => column,
  );

  Expression<T> playlistEntriesRefs<T extends Object>(
    Expression<T> Function($$PlaylistEntriesTableAnnotationComposer a) f,
  ) {
    final $$PlaylistEntriesTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.playlistEntries,
      getReferencedColumn: (t) => t.playlistId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$PlaylistEntriesTableAnnotationComposer(
            $db: $db,
            $table: $db.playlistEntries,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$PlaylistsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $PlaylistsTable,
          PlaylistRow,
          $$PlaylistsTableFilterComposer,
          $$PlaylistsTableOrderingComposer,
          $$PlaylistsTableAnnotationComposer,
          $$PlaylistsTableCreateCompanionBuilder,
          $$PlaylistsTableUpdateCompanionBuilder,
          (PlaylistRow, $$PlaylistsTableReferences),
          PlaylistRow,
          PrefetchHooks Function({bool playlistEntriesRefs})
        > {
  $$PlaylistsTableTableManager(_$AppDatabase db, $PlaylistsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$PlaylistsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$PlaylistsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$PlaylistsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<int?> createdAtMs = const Value.absent(),
                Value<int?> updatedAtMs = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => PlaylistsCompanion(
                id: id,
                name: name,
                createdAtMs: createdAtMs,
                updatedAtMs: updatedAtMs,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String name,
                Value<int?> createdAtMs = const Value.absent(),
                Value<int?> updatedAtMs = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => PlaylistsCompanion.insert(
                id: id,
                name: name,
                createdAtMs: createdAtMs,
                updatedAtMs: updatedAtMs,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable(table),
                  $$PlaylistsTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({playlistEntriesRefs = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [
                if (playlistEntriesRefs) db.playlistEntries,
              ],
              addJoins: null,
              getPrefetchedDataCallback: (items) async {
                return [
                  if (playlistEntriesRefs)
                    await $_getPrefetchedData<
                      PlaylistRow,
                      $PlaylistsTable,
                      PlaylistEntryRow
                    >(
                      currentTable: table,
                      referencedTable: $$PlaylistsTableReferences
                          ._playlistEntriesRefsTable(db),
                      managerFromTypedResult: (p0) =>
                          $$PlaylistsTableReferences(
                            db,
                            table,
                            p0,
                          ).playlistEntriesRefs,
                      referencedItemsForCurrentItem: (item, referencedItems) =>
                          referencedItems.where((e) => e.playlistId == item.id),
                      typedResults: items,
                    ),
                ];
              },
            );
          },
        ),
      );
}

typedef $$PlaylistsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $PlaylistsTable,
      PlaylistRow,
      $$PlaylistsTableFilterComposer,
      $$PlaylistsTableOrderingComposer,
      $$PlaylistsTableAnnotationComposer,
      $$PlaylistsTableCreateCompanionBuilder,
      $$PlaylistsTableUpdateCompanionBuilder,
      (PlaylistRow, $$PlaylistsTableReferences),
      PlaylistRow,
      PrefetchHooks Function({bool playlistEntriesRefs})
    >;
typedef $$PlaylistEntriesTableCreateCompanionBuilder =
    PlaylistEntriesCompanion Function({
      required String playlistId,
      required String trackId,
      required int positionIndex,
      Value<int> rowid,
    });
typedef $$PlaylistEntriesTableUpdateCompanionBuilder =
    PlaylistEntriesCompanion Function({
      Value<String> playlistId,
      Value<String> trackId,
      Value<int> positionIndex,
      Value<int> rowid,
    });

final class $$PlaylistEntriesTableReferences
    extends
        BaseReferences<_$AppDatabase, $PlaylistEntriesTable, PlaylistEntryRow> {
  $$PlaylistEntriesTableReferences(
    super.$_db,
    super.$_table,
    super.$_typedResult,
  );

  static $PlaylistsTable _playlistIdTable(_$AppDatabase db) =>
      db.playlists.createAlias(
        $_aliasNameGenerator(db.playlistEntries.playlistId, db.playlists.id),
      );

  $$PlaylistsTableProcessedTableManager get playlistId {
    final $_column = $_itemColumn<String>('playlist_id')!;

    final manager = $$PlaylistsTableTableManager(
      $_db,
      $_db.playlists,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_playlistIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }
}

class $$PlaylistEntriesTableFilterComposer
    extends Composer<_$AppDatabase, $PlaylistEntriesTable> {
  $$PlaylistEntriesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get trackId => $composableBuilder(
    column: $table.trackId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get positionIndex => $composableBuilder(
    column: $table.positionIndex,
    builder: (column) => ColumnFilters(column),
  );

  $$PlaylistsTableFilterComposer get playlistId {
    final $$PlaylistsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.playlistId,
      referencedTable: $db.playlists,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$PlaylistsTableFilterComposer(
            $db: $db,
            $table: $db.playlists,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$PlaylistEntriesTableOrderingComposer
    extends Composer<_$AppDatabase, $PlaylistEntriesTable> {
  $$PlaylistEntriesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get trackId => $composableBuilder(
    column: $table.trackId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get positionIndex => $composableBuilder(
    column: $table.positionIndex,
    builder: (column) => ColumnOrderings(column),
  );

  $$PlaylistsTableOrderingComposer get playlistId {
    final $$PlaylistsTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.playlistId,
      referencedTable: $db.playlists,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$PlaylistsTableOrderingComposer(
            $db: $db,
            $table: $db.playlists,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$PlaylistEntriesTableAnnotationComposer
    extends Composer<_$AppDatabase, $PlaylistEntriesTable> {
  $$PlaylistEntriesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get trackId =>
      $composableBuilder(column: $table.trackId, builder: (column) => column);

  GeneratedColumn<int> get positionIndex => $composableBuilder(
    column: $table.positionIndex,
    builder: (column) => column,
  );

  $$PlaylistsTableAnnotationComposer get playlistId {
    final $$PlaylistsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.playlistId,
      referencedTable: $db.playlists,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$PlaylistsTableAnnotationComposer(
            $db: $db,
            $table: $db.playlists,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$PlaylistEntriesTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $PlaylistEntriesTable,
          PlaylistEntryRow,
          $$PlaylistEntriesTableFilterComposer,
          $$PlaylistEntriesTableOrderingComposer,
          $$PlaylistEntriesTableAnnotationComposer,
          $$PlaylistEntriesTableCreateCompanionBuilder,
          $$PlaylistEntriesTableUpdateCompanionBuilder,
          (PlaylistEntryRow, $$PlaylistEntriesTableReferences),
          PlaylistEntryRow,
          PrefetchHooks Function({bool playlistId})
        > {
  $$PlaylistEntriesTableTableManager(
    _$AppDatabase db,
    $PlaylistEntriesTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$PlaylistEntriesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$PlaylistEntriesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$PlaylistEntriesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> playlistId = const Value.absent(),
                Value<String> trackId = const Value.absent(),
                Value<int> positionIndex = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => PlaylistEntriesCompanion(
                playlistId: playlistId,
                trackId: trackId,
                positionIndex: positionIndex,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String playlistId,
                required String trackId,
                required int positionIndex,
                Value<int> rowid = const Value.absent(),
              }) => PlaylistEntriesCompanion.insert(
                playlistId: playlistId,
                trackId: trackId,
                positionIndex: positionIndex,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable(table),
                  $$PlaylistEntriesTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({playlistId = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [],
              addJoins:
                  <
                    T extends TableManagerState<
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic
                    >
                  >(state) {
                    if (playlistId) {
                      state = state.withJoin(
                        currentTable: table,
                        currentColumn: table.playlistId,
                        referencedTable: $$PlaylistEntriesTableReferences
                            ._playlistIdTable(db),
                        referencedColumn: $$PlaylistEntriesTableReferences
                            ._playlistIdTable(db)
                            .id,
                      ) as T;
                    }

                    return state;
                  },
              getPrefetchedDataCallback: (items) async {
                return [];
              },
            );
          },
        ),
      );
}

typedef $$PlaylistEntriesTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $PlaylistEntriesTable,
      PlaylistEntryRow,
      $$PlaylistEntriesTableFilterComposer,
      $$PlaylistEntriesTableOrderingComposer,
      $$PlaylistEntriesTableAnnotationComposer,
      $$PlaylistEntriesTableCreateCompanionBuilder,
      $$PlaylistEntriesTableUpdateCompanionBuilder,
      (PlaylistEntryRow, $$PlaylistEntriesTableReferences),
      PlaylistEntryRow,
      PrefetchHooks Function({bool playlistId})
    >;
typedef $$InteractionEventsTableCreateCompanionBuilder =
    InteractionEventsCompanion Function({
      Value<int> id,
      required String trackId,
      required String eventType,
      required double reward,
      required int hourOfDay,
      required int dayOfWeek,
      Value<String?> moodContext,
      required int createdAtMs,
    });
typedef $$InteractionEventsTableUpdateCompanionBuilder =
    InteractionEventsCompanion Function({
      Value<int> id,
      Value<String> trackId,
      Value<String> eventType,
      Value<double> reward,
      Value<int> hourOfDay,
      Value<int> dayOfWeek,
      Value<String?> moodContext,
      Value<int> createdAtMs,
    });

class $$InteractionEventsTableFilterComposer
    extends Composer<_$AppDatabase, $InteractionEventsTable> {
  $$InteractionEventsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get trackId => $composableBuilder(
    column: $table.trackId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get eventType => $composableBuilder(
    column: $table.eventType,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get reward => $composableBuilder(
    column: $table.reward,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get hourOfDay => $composableBuilder(
    column: $table.hourOfDay,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get dayOfWeek => $composableBuilder(
    column: $table.dayOfWeek,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get moodContext => $composableBuilder(
    column: $table.moodContext,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get createdAtMs => $composableBuilder(
    column: $table.createdAtMs,
    builder: (column) => ColumnFilters(column),
  );
}

class $$InteractionEventsTableOrderingComposer
    extends Composer<_$AppDatabase, $InteractionEventsTable> {
  $$InteractionEventsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get trackId => $composableBuilder(
    column: $table.trackId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get eventType => $composableBuilder(
    column: $table.eventType,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get reward => $composableBuilder(
    column: $table.reward,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get hourOfDay => $composableBuilder(
    column: $table.hourOfDay,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get dayOfWeek => $composableBuilder(
    column: $table.dayOfWeek,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get moodContext => $composableBuilder(
    column: $table.moodContext,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get createdAtMs => $composableBuilder(
    column: $table.createdAtMs,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$InteractionEventsTableAnnotationComposer
    extends Composer<_$AppDatabase, $InteractionEventsTable> {
  $$InteractionEventsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get trackId =>
      $composableBuilder(column: $table.trackId, builder: (column) => column);

  GeneratedColumn<String> get eventType =>
      $composableBuilder(column: $table.eventType, builder: (column) => column);

  GeneratedColumn<double> get reward =>
      $composableBuilder(column: $table.reward, builder: (column) => column);

  GeneratedColumn<int> get hourOfDay =>
      $composableBuilder(column: $table.hourOfDay, builder: (column) => column);

  GeneratedColumn<int> get dayOfWeek =>
      $composableBuilder(column: $table.dayOfWeek, builder: (column) => column);

  GeneratedColumn<String> get moodContext => $composableBuilder(
    column: $table.moodContext,
    builder: (column) => column,
  );

  GeneratedColumn<int> get createdAtMs => $composableBuilder(
    column: $table.createdAtMs,
    builder: (column) => column,
  );
}

class $$InteractionEventsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $InteractionEventsTable,
          InteractionEventRow,
          $$InteractionEventsTableFilterComposer,
          $$InteractionEventsTableOrderingComposer,
          $$InteractionEventsTableAnnotationComposer,
          $$InteractionEventsTableCreateCompanionBuilder,
          $$InteractionEventsTableUpdateCompanionBuilder,
          (
            InteractionEventRow,
            BaseReferences<
              _$AppDatabase,
              $InteractionEventsTable,
              InteractionEventRow
            >,
          ),
          InteractionEventRow,
          PrefetchHooks Function()
        > {
  $$InteractionEventsTableTableManager(
    _$AppDatabase db,
    $InteractionEventsTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$InteractionEventsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$InteractionEventsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$InteractionEventsTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<String> trackId = const Value.absent(),
                Value<String> eventType = const Value.absent(),
                Value<double> reward = const Value.absent(),
                Value<int> hourOfDay = const Value.absent(),
                Value<int> dayOfWeek = const Value.absent(),
                Value<String?> moodContext = const Value.absent(),
                Value<int> createdAtMs = const Value.absent(),
              }) => InteractionEventsCompanion(
                id: id,
                trackId: trackId,
                eventType: eventType,
                reward: reward,
                hourOfDay: hourOfDay,
                dayOfWeek: dayOfWeek,
                moodContext: moodContext,
                createdAtMs: createdAtMs,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                required String trackId,
                required String eventType,
                required double reward,
                required int hourOfDay,
                required int dayOfWeek,
                Value<String?> moodContext = const Value.absent(),
                required int createdAtMs,
              }) => InteractionEventsCompanion.insert(
                id: id,
                trackId: trackId,
                eventType: eventType,
                reward: reward,
                hourOfDay: hourOfDay,
                dayOfWeek: dayOfWeek,
                moodContext: moodContext,
                createdAtMs: createdAtMs,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$InteractionEventsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $InteractionEventsTable,
      InteractionEventRow,
      $$InteractionEventsTableFilterComposer,
      $$InteractionEventsTableOrderingComposer,
      $$InteractionEventsTableAnnotationComposer,
      $$InteractionEventsTableCreateCompanionBuilder,
      $$InteractionEventsTableUpdateCompanionBuilder,
      (
        InteractionEventRow,
        BaseReferences<
          _$AppDatabase,
          $InteractionEventsTable,
          InteractionEventRow
        >,
      ),
      InteractionEventRow,
      PrefetchHooks Function()
    >;
typedef $$AiModelStateTableCreateCompanionBuilder =
    AiModelStateCompanion Function({
      Value<int> singletonId,
      required String stateJson,
      Value<int> trainedEventCount,
      required int updatedAtMs,
    });
typedef $$AiModelStateTableUpdateCompanionBuilder =
    AiModelStateCompanion Function({
      Value<int> singletonId,
      Value<String> stateJson,
      Value<int> trainedEventCount,
      Value<int> updatedAtMs,
    });

class $$AiModelStateTableFilterComposer
    extends Composer<_$AppDatabase, $AiModelStateTable> {
  $$AiModelStateTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get singletonId => $composableBuilder(
    column: $table.singletonId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get stateJson => $composableBuilder(
    column: $table.stateJson,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get trainedEventCount => $composableBuilder(
    column: $table.trainedEventCount,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get updatedAtMs => $composableBuilder(
    column: $table.updatedAtMs,
    builder: (column) => ColumnFilters(column),
  );
}

class $$AiModelStateTableOrderingComposer
    extends Composer<_$AppDatabase, $AiModelStateTable> {
  $$AiModelStateTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get singletonId => $composableBuilder(
    column: $table.singletonId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get stateJson => $composableBuilder(
    column: $table.stateJson,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get trainedEventCount => $composableBuilder(
    column: $table.trainedEventCount,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get updatedAtMs => $composableBuilder(
    column: $table.updatedAtMs,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$AiModelStateTableAnnotationComposer
    extends Composer<_$AppDatabase, $AiModelStateTable> {
  $$AiModelStateTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get singletonId => $composableBuilder(
    column: $table.singletonId,
    builder: (column) => column,
  );

  GeneratedColumn<String> get stateJson =>
      $composableBuilder(column: $table.stateJson, builder: (column) => column);

  GeneratedColumn<int> get trainedEventCount => $composableBuilder(
    column: $table.trainedEventCount,
    builder: (column) => column,
  );

  GeneratedColumn<int> get updatedAtMs => $composableBuilder(
    column: $table.updatedAtMs,
    builder: (column) => column,
  );
}

class $$AiModelStateTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $AiModelStateTable,
          AiModelStateRow,
          $$AiModelStateTableFilterComposer,
          $$AiModelStateTableOrderingComposer,
          $$AiModelStateTableAnnotationComposer,
          $$AiModelStateTableCreateCompanionBuilder,
          $$AiModelStateTableUpdateCompanionBuilder,
          (
            AiModelStateRow,
            BaseReferences<_$AppDatabase, $AiModelStateTable, AiModelStateRow>,
          ),
          AiModelStateRow,
          PrefetchHooks Function()
        > {
  $$AiModelStateTableTableManager(_$AppDatabase db, $AiModelStateTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$AiModelStateTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$AiModelStateTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$AiModelStateTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> singletonId = const Value.absent(),
                Value<String> stateJson = const Value.absent(),
                Value<int> trainedEventCount = const Value.absent(),
                Value<int> updatedAtMs = const Value.absent(),
              }) => AiModelStateCompanion(
                singletonId: singletonId,
                stateJson: stateJson,
                trainedEventCount: trainedEventCount,
                updatedAtMs: updatedAtMs,
              ),
          createCompanionCallback:
              ({
                Value<int> singletonId = const Value.absent(),
                required String stateJson,
                Value<int> trainedEventCount = const Value.absent(),
                required int updatedAtMs,
              }) => AiModelStateCompanion.insert(
                singletonId: singletonId,
                stateJson: stateJson,
                trainedEventCount: trainedEventCount,
                updatedAtMs: updatedAtMs,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$AiModelStateTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $AiModelStateTable,
      AiModelStateRow,
      $$AiModelStateTableFilterComposer,
      $$AiModelStateTableOrderingComposer,
      $$AiModelStateTableAnnotationComposer,
      $$AiModelStateTableCreateCompanionBuilder,
      $$AiModelStateTableUpdateCompanionBuilder,
      (
        AiModelStateRow,
        BaseReferences<_$AppDatabase, $AiModelStateTable, AiModelStateRow>,
      ),
      AiModelStateRow,
      PrefetchHooks Function()
    >;
typedef $$DeviceDspProfilesTableCreateCompanionBuilder =
    DeviceDspProfilesCompanion Function({
      required String deviceId,
      required String profileJson,
      required int updatedAtMs,
      Value<int> rowid,
    });
typedef $$DeviceDspProfilesTableUpdateCompanionBuilder =
    DeviceDspProfilesCompanion Function({
      Value<String> deviceId,
      Value<String> profileJson,
      Value<int> updatedAtMs,
      Value<int> rowid,
    });

class $$DeviceDspProfilesTableFilterComposer
    extends Composer<_$AppDatabase, $DeviceDspProfilesTable> {
  $$DeviceDspProfilesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get deviceId => $composableBuilder(
    column: $table.deviceId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get profileJson => $composableBuilder(
    column: $table.profileJson,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get updatedAtMs => $composableBuilder(
    column: $table.updatedAtMs,
    builder: (column) => ColumnFilters(column),
  );
}

class $$DeviceDspProfilesTableOrderingComposer
    extends Composer<_$AppDatabase, $DeviceDspProfilesTable> {
  $$DeviceDspProfilesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get deviceId => $composableBuilder(
    column: $table.deviceId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get profileJson => $composableBuilder(
    column: $table.profileJson,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get updatedAtMs => $composableBuilder(
    column: $table.updatedAtMs,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$DeviceDspProfilesTableAnnotationComposer
    extends Composer<_$AppDatabase, $DeviceDspProfilesTable> {
  $$DeviceDspProfilesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get deviceId =>
      $composableBuilder(column: $table.deviceId, builder: (column) => column);

  GeneratedColumn<String> get profileJson => $composableBuilder(
    column: $table.profileJson,
    builder: (column) => column,
  );

  GeneratedColumn<int> get updatedAtMs => $composableBuilder(
    column: $table.updatedAtMs,
    builder: (column) => column,
  );
}

class $$DeviceDspProfilesTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $DeviceDspProfilesTable,
          DeviceDspProfileRow,
          $$DeviceDspProfilesTableFilterComposer,
          $$DeviceDspProfilesTableOrderingComposer,
          $$DeviceDspProfilesTableAnnotationComposer,
          $$DeviceDspProfilesTableCreateCompanionBuilder,
          $$DeviceDspProfilesTableUpdateCompanionBuilder,
          (
            DeviceDspProfileRow,
            BaseReferences<
              _$AppDatabase,
              $DeviceDspProfilesTable,
              DeviceDspProfileRow
            >,
          ),
          DeviceDspProfileRow,
          PrefetchHooks Function()
        > {
  $$DeviceDspProfilesTableTableManager(
    _$AppDatabase db,
    $DeviceDspProfilesTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$DeviceDspProfilesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$DeviceDspProfilesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$DeviceDspProfilesTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<String> deviceId = const Value.absent(),
                Value<String> profileJson = const Value.absent(),
                Value<int> updatedAtMs = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => DeviceDspProfilesCompanion(
                deviceId: deviceId,
                profileJson: profileJson,
                updatedAtMs: updatedAtMs,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String deviceId,
                required String profileJson,
                required int updatedAtMs,
                Value<int> rowid = const Value.absent(),
              }) => DeviceDspProfilesCompanion.insert(
                deviceId: deviceId,
                profileJson: profileJson,
                updatedAtMs: updatedAtMs,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$DeviceDspProfilesTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $DeviceDspProfilesTable,
      DeviceDspProfileRow,
      $$DeviceDspProfilesTableFilterComposer,
      $$DeviceDspProfilesTableOrderingComposer,
      $$DeviceDspProfilesTableAnnotationComposer,
      $$DeviceDspProfilesTableCreateCompanionBuilder,
      $$DeviceDspProfilesTableUpdateCompanionBuilder,
      (
        DeviceDspProfileRow,
        BaseReferences<
          _$AppDatabase,
          $DeviceDspProfilesTable,
          DeviceDspProfileRow
        >,
      ),
      DeviceDspProfileRow,
      PrefetchHooks Function()
    >;
typedef $$LayoutConfigsTableCreateCompanionBuilder =
    LayoutConfigsCompanion Function({
      required String screenId,
      required String configJson,
      required int updatedAtMs,
      Value<int> rowid,
    });
typedef $$LayoutConfigsTableUpdateCompanionBuilder =
    LayoutConfigsCompanion Function({
      Value<String> screenId,
      Value<String> configJson,
      Value<int> updatedAtMs,
      Value<int> rowid,
    });

class $$LayoutConfigsTableFilterComposer
    extends Composer<_$AppDatabase, $LayoutConfigsTable> {
  $$LayoutConfigsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get screenId => $composableBuilder(
    column: $table.screenId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get configJson => $composableBuilder(
    column: $table.configJson,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get updatedAtMs => $composableBuilder(
    column: $table.updatedAtMs,
    builder: (column) => ColumnFilters(column),
  );
}

class $$LayoutConfigsTableOrderingComposer
    extends Composer<_$AppDatabase, $LayoutConfigsTable> {
  $$LayoutConfigsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get screenId => $composableBuilder(
    column: $table.screenId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get configJson => $composableBuilder(
    column: $table.configJson,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get updatedAtMs => $composableBuilder(
    column: $table.updatedAtMs,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$LayoutConfigsTableAnnotationComposer
    extends Composer<_$AppDatabase, $LayoutConfigsTable> {
  $$LayoutConfigsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get screenId =>
      $composableBuilder(column: $table.screenId, builder: (column) => column);

  GeneratedColumn<String> get configJson => $composableBuilder(
    column: $table.configJson,
    builder: (column) => column,
  );

  GeneratedColumn<int> get updatedAtMs => $composableBuilder(
    column: $table.updatedAtMs,
    builder: (column) => column,
  );
}

class $$LayoutConfigsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $LayoutConfigsTable,
          LayoutConfigRow,
          $$LayoutConfigsTableFilterComposer,
          $$LayoutConfigsTableOrderingComposer,
          $$LayoutConfigsTableAnnotationComposer,
          $$LayoutConfigsTableCreateCompanionBuilder,
          $$LayoutConfigsTableUpdateCompanionBuilder,
          (
            LayoutConfigRow,
            BaseReferences<_$AppDatabase, $LayoutConfigsTable, LayoutConfigRow>,
          ),
          LayoutConfigRow,
          PrefetchHooks Function()
        > {
  $$LayoutConfigsTableTableManager(_$AppDatabase db, $LayoutConfigsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$LayoutConfigsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$LayoutConfigsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$LayoutConfigsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> screenId = const Value.absent(),
                Value<String> configJson = const Value.absent(),
                Value<int> updatedAtMs = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => LayoutConfigsCompanion(
                screenId: screenId,
                configJson: configJson,
                updatedAtMs: updatedAtMs,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String screenId,
                required String configJson,
                required int updatedAtMs,
                Value<int> rowid = const Value.absent(),
              }) => LayoutConfigsCompanion.insert(
                screenId: screenId,
                configJson: configJson,
                updatedAtMs: updatedAtMs,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$LayoutConfigsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $LayoutConfigsTable,
      LayoutConfigRow,
      $$LayoutConfigsTableFilterComposer,
      $$LayoutConfigsTableOrderingComposer,
      $$LayoutConfigsTableAnnotationComposer,
      $$LayoutConfigsTableCreateCompanionBuilder,
      $$LayoutConfigsTableUpdateCompanionBuilder,
      (
        LayoutConfigRow,
        BaseReferences<_$AppDatabase, $LayoutConfigsTable, LayoutConfigRow>,
      ),
      LayoutConfigRow,
      PrefetchHooks Function()
    >;
typedef $$InstalledPluginsTableCreateCompanionBuilder =
    InstalledPluginsCompanion Function({
      required String pluginId,
      required String manifestJson,
      required String installDirPath,
      Value<bool> enabled,
      Value<int> priorityOrder,
      Value<String> configJson,
      required int installedAtMs,
      Value<int> rowid,
    });
typedef $$InstalledPluginsTableUpdateCompanionBuilder =
    InstalledPluginsCompanion Function({
      Value<String> pluginId,
      Value<String> manifestJson,
      Value<String> installDirPath,
      Value<bool> enabled,
      Value<int> priorityOrder,
      Value<String> configJson,
      Value<int> installedAtMs,
      Value<int> rowid,
    });

class $$InstalledPluginsTableFilterComposer
    extends Composer<_$AppDatabase, $InstalledPluginsTable> {
  $$InstalledPluginsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get pluginId => $composableBuilder(
    column: $table.pluginId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get manifestJson => $composableBuilder(
    column: $table.manifestJson,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get installDirPath => $composableBuilder(
    column: $table.installDirPath,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get enabled => $composableBuilder(
    column: $table.enabled,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get priorityOrder => $composableBuilder(
    column: $table.priorityOrder,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get configJson => $composableBuilder(
    column: $table.configJson,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get installedAtMs => $composableBuilder(
    column: $table.installedAtMs,
    builder: (column) => ColumnFilters(column),
  );
}

class $$InstalledPluginsTableOrderingComposer
    extends Composer<_$AppDatabase, $InstalledPluginsTable> {
  $$InstalledPluginsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get pluginId => $composableBuilder(
    column: $table.pluginId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get manifestJson => $composableBuilder(
    column: $table.manifestJson,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get installDirPath => $composableBuilder(
    column: $table.installDirPath,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get enabled => $composableBuilder(
    column: $table.enabled,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get priorityOrder => $composableBuilder(
    column: $table.priorityOrder,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get configJson => $composableBuilder(
    column: $table.configJson,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get installedAtMs => $composableBuilder(
    column: $table.installedAtMs,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$InstalledPluginsTableAnnotationComposer
    extends Composer<_$AppDatabase, $InstalledPluginsTable> {
  $$InstalledPluginsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get pluginId =>
      $composableBuilder(column: $table.pluginId, builder: (column) => column);

  GeneratedColumn<String> get manifestJson => $composableBuilder(
    column: $table.manifestJson,
    builder: (column) => column,
  );

  GeneratedColumn<String> get installDirPath => $composableBuilder(
    column: $table.installDirPath,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get enabled =>
      $composableBuilder(column: $table.enabled, builder: (column) => column);

  GeneratedColumn<int> get priorityOrder => $composableBuilder(
    column: $table.priorityOrder,
    builder: (column) => column,
  );

  GeneratedColumn<String> get configJson => $composableBuilder(
    column: $table.configJson,
    builder: (column) => column,
  );

  GeneratedColumn<int> get installedAtMs => $composableBuilder(
    column: $table.installedAtMs,
    builder: (column) => column,
  );
}

class $$InstalledPluginsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $InstalledPluginsTable,
          InstalledPluginRow,
          $$InstalledPluginsTableFilterComposer,
          $$InstalledPluginsTableOrderingComposer,
          $$InstalledPluginsTableAnnotationComposer,
          $$InstalledPluginsTableCreateCompanionBuilder,
          $$InstalledPluginsTableUpdateCompanionBuilder,
          (
            InstalledPluginRow,
            BaseReferences<
              _$AppDatabase,
              $InstalledPluginsTable,
              InstalledPluginRow
            >,
          ),
          InstalledPluginRow,
          PrefetchHooks Function()
        > {
  $$InstalledPluginsTableTableManager(
    _$AppDatabase db,
    $InstalledPluginsTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$InstalledPluginsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$InstalledPluginsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$InstalledPluginsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> pluginId = const Value.absent(),
                Value<String> manifestJson = const Value.absent(),
                Value<String> installDirPath = const Value.absent(),
                Value<bool> enabled = const Value.absent(),
                Value<int> priorityOrder = const Value.absent(),
                Value<String> configJson = const Value.absent(),
                Value<int> installedAtMs = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => InstalledPluginsCompanion(
                pluginId: pluginId,
                manifestJson: manifestJson,
                installDirPath: installDirPath,
                enabled: enabled,
                priorityOrder: priorityOrder,
                configJson: configJson,
                installedAtMs: installedAtMs,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String pluginId,
                required String manifestJson,
                required String installDirPath,
                Value<bool> enabled = const Value.absent(),
                Value<int> priorityOrder = const Value.absent(),
                Value<String> configJson = const Value.absent(),
                required int installedAtMs,
                Value<int> rowid = const Value.absent(),
              }) => InstalledPluginsCompanion.insert(
                pluginId: pluginId,
                manifestJson: manifestJson,
                installDirPath: installDirPath,
                enabled: enabled,
                priorityOrder: priorityOrder,
                configJson: configJson,
                installedAtMs: installedAtMs,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$InstalledPluginsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $InstalledPluginsTable,
      InstalledPluginRow,
      $$InstalledPluginsTableFilterComposer,
      $$InstalledPluginsTableOrderingComposer,
      $$InstalledPluginsTableAnnotationComposer,
      $$InstalledPluginsTableCreateCompanionBuilder,
      $$InstalledPluginsTableUpdateCompanionBuilder,
      (
        InstalledPluginRow,
        BaseReferences<
          _$AppDatabase,
          $InstalledPluginsTable,
          InstalledPluginRow
        >,
      ),
      InstalledPluginRow,
      PrefetchHooks Function()
    >;
typedef $$PluginRepositoriesTableCreateCompanionBuilder =
    PluginRepositoriesCompanion Function({
      required String url,
      required String name,
      Value<int?> lastSyncedAtMs,
      Value<int> rowid,
    });
typedef $$PluginRepositoriesTableUpdateCompanionBuilder =
    PluginRepositoriesCompanion Function({
      Value<String> url,
      Value<String> name,
      Value<int?> lastSyncedAtMs,
      Value<int> rowid,
    });

class $$PluginRepositoriesTableFilterComposer
    extends Composer<_$AppDatabase, $PluginRepositoriesTable> {
  $$PluginRepositoriesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get url => $composableBuilder(
    column: $table.url,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get lastSyncedAtMs => $composableBuilder(
    column: $table.lastSyncedAtMs,
    builder: (column) => ColumnFilters(column),
  );
}

class $$PluginRepositoriesTableOrderingComposer
    extends Composer<_$AppDatabase, $PluginRepositoriesTable> {
  $$PluginRepositoriesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get url => $composableBuilder(
    column: $table.url,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get lastSyncedAtMs => $composableBuilder(
    column: $table.lastSyncedAtMs,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$PluginRepositoriesTableAnnotationComposer
    extends Composer<_$AppDatabase, $PluginRepositoriesTable> {
  $$PluginRepositoriesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get url =>
      $composableBuilder(column: $table.url, builder: (column) => column);

  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<int> get lastSyncedAtMs => $composableBuilder(
    column: $table.lastSyncedAtMs,
    builder: (column) => column,
  );
}

class $$PluginRepositoriesTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $PluginRepositoriesTable,
          PluginRepositoryRow,
          $$PluginRepositoriesTableFilterComposer,
          $$PluginRepositoriesTableOrderingComposer,
          $$PluginRepositoriesTableAnnotationComposer,
          $$PluginRepositoriesTableCreateCompanionBuilder,
          $$PluginRepositoriesTableUpdateCompanionBuilder,
          (
            PluginRepositoryRow,
            BaseReferences<
              _$AppDatabase,
              $PluginRepositoriesTable,
              PluginRepositoryRow
            >,
          ),
          PluginRepositoryRow,
          PrefetchHooks Function()
        > {
  $$PluginRepositoriesTableTableManager(
    _$AppDatabase db,
    $PluginRepositoriesTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$PluginRepositoriesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$PluginRepositoriesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$PluginRepositoriesTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<String> url = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<int?> lastSyncedAtMs = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => PluginRepositoriesCompanion(
                url: url,
                name: name,
                lastSyncedAtMs: lastSyncedAtMs,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String url,
                required String name,
                Value<int?> lastSyncedAtMs = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => PluginRepositoriesCompanion.insert(
                url: url,
                name: name,
                lastSyncedAtMs: lastSyncedAtMs,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$PluginRepositoriesTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $PluginRepositoriesTable,
      PluginRepositoryRow,
      $$PluginRepositoriesTableFilterComposer,
      $$PluginRepositoriesTableOrderingComposer,
      $$PluginRepositoriesTableAnnotationComposer,
      $$PluginRepositoriesTableCreateCompanionBuilder,
      $$PluginRepositoriesTableUpdateCompanionBuilder,
      (
        PluginRepositoryRow,
        BaseReferences<
          _$AppDatabase,
          $PluginRepositoriesTable,
          PluginRepositoryRow
        >,
      ),
      PluginRepositoryRow,
      PrefetchHooks Function()
    >;
typedef $$SmartPlaylistsTableCreateCompanionBuilder =
    SmartPlaylistsCompanion Function({
      required String id,
      required String name,
      required String rulesJson,
      required int updatedAtMs,
      Value<int> rowid,
    });
typedef $$SmartPlaylistsTableUpdateCompanionBuilder =
    SmartPlaylistsCompanion Function({
      Value<String> id,
      Value<String> name,
      Value<String> rulesJson,
      Value<int> updatedAtMs,
      Value<int> rowid,
    });

class $$SmartPlaylistsTableFilterComposer
    extends Composer<_$AppDatabase, $SmartPlaylistsTable> {
  $$SmartPlaylistsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get rulesJson => $composableBuilder(
    column: $table.rulesJson,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get updatedAtMs => $composableBuilder(
    column: $table.updatedAtMs,
    builder: (column) => ColumnFilters(column),
  );
}

class $$SmartPlaylistsTableOrderingComposer
    extends Composer<_$AppDatabase, $SmartPlaylistsTable> {
  $$SmartPlaylistsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get rulesJson => $composableBuilder(
    column: $table.rulesJson,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get updatedAtMs => $composableBuilder(
    column: $table.updatedAtMs,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$SmartPlaylistsTableAnnotationComposer
    extends Composer<_$AppDatabase, $SmartPlaylistsTable> {
  $$SmartPlaylistsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<String> get rulesJson =>
      $composableBuilder(column: $table.rulesJson, builder: (column) => column);

  GeneratedColumn<int> get updatedAtMs => $composableBuilder(
    column: $table.updatedAtMs,
    builder: (column) => column,
  );
}

class $$SmartPlaylistsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $SmartPlaylistsTable,
          SmartPlaylist,
          $$SmartPlaylistsTableFilterComposer,
          $$SmartPlaylistsTableOrderingComposer,
          $$SmartPlaylistsTableAnnotationComposer,
          $$SmartPlaylistsTableCreateCompanionBuilder,
          $$SmartPlaylistsTableUpdateCompanionBuilder,
          (
            SmartPlaylist,
            BaseReferences<_$AppDatabase, $SmartPlaylistsTable, SmartPlaylist>,
          ),
          SmartPlaylist,
          PrefetchHooks Function()
        > {
  $$SmartPlaylistsTableTableManager(
    _$AppDatabase db,
    $SmartPlaylistsTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$SmartPlaylistsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$SmartPlaylistsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$SmartPlaylistsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<String> rulesJson = const Value.absent(),
                Value<int> updatedAtMs = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => SmartPlaylistsCompanion(
                id: id,
                name: name,
                rulesJson: rulesJson,
                updatedAtMs: updatedAtMs,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String name,
                required String rulesJson,
                required int updatedAtMs,
                Value<int> rowid = const Value.absent(),
              }) => SmartPlaylistsCompanion.insert(
                id: id,
                name: name,
                rulesJson: rulesJson,
                updatedAtMs: updatedAtMs,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$SmartPlaylistsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $SmartPlaylistsTable,
      SmartPlaylist,
      $$SmartPlaylistsTableFilterComposer,
      $$SmartPlaylistsTableOrderingComposer,
      $$SmartPlaylistsTableAnnotationComposer,
      $$SmartPlaylistsTableCreateCompanionBuilder,
      $$SmartPlaylistsTableUpdateCompanionBuilder,
      (
        SmartPlaylist,
        BaseReferences<_$AppDatabase, $SmartPlaylistsTable, SmartPlaylist>,
      ),
      SmartPlaylist,
      PrefetchHooks Function()
    >;
typedef $$TrackArchiveMetaTableTableCreateCompanionBuilder =
    TrackArchiveMetaTableCompanion Function({
      required String trackId,
      Value<String?> personalNote,
      Value<int?> goldenLineIndex,
      Value<String?> lyricVideoMoodOverride,
      required int updatedAtMs,
      Value<int> rowid,
    });
typedef $$TrackArchiveMetaTableTableUpdateCompanionBuilder =
    TrackArchiveMetaTableCompanion Function({
      Value<String> trackId,
      Value<String?> personalNote,
      Value<int?> goldenLineIndex,
      Value<String?> lyricVideoMoodOverride,
      Value<int> updatedAtMs,
      Value<int> rowid,
    });

class $$TrackArchiveMetaTableTableFilterComposer
    extends Composer<_$AppDatabase, $TrackArchiveMetaTableTable> {
  $$TrackArchiveMetaTableTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get trackId => $composableBuilder(
    column: $table.trackId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get personalNote => $composableBuilder(
    column: $table.personalNote,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get goldenLineIndex => $composableBuilder(
    column: $table.goldenLineIndex,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get lyricVideoMoodOverride => $composableBuilder(
    column: $table.lyricVideoMoodOverride,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get updatedAtMs => $composableBuilder(
    column: $table.updatedAtMs,
    builder: (column) => ColumnFilters(column),
  );
}

class $$TrackArchiveMetaTableTableOrderingComposer
    extends Composer<_$AppDatabase, $TrackArchiveMetaTableTable> {
  $$TrackArchiveMetaTableTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get trackId => $composableBuilder(
    column: $table.trackId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get personalNote => $composableBuilder(
    column: $table.personalNote,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get goldenLineIndex => $composableBuilder(
    column: $table.goldenLineIndex,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get lyricVideoMoodOverride => $composableBuilder(
    column: $table.lyricVideoMoodOverride,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get updatedAtMs => $composableBuilder(
    column: $table.updatedAtMs,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$TrackArchiveMetaTableTableAnnotationComposer
    extends Composer<_$AppDatabase, $TrackArchiveMetaTableTable> {
  $$TrackArchiveMetaTableTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get trackId =>
      $composableBuilder(column: $table.trackId, builder: (column) => column);

  GeneratedColumn<String> get personalNote => $composableBuilder(
    column: $table.personalNote,
    builder: (column) => column,
  );

  GeneratedColumn<int> get goldenLineIndex => $composableBuilder(
    column: $table.goldenLineIndex,
    builder: (column) => column,
  );

  GeneratedColumn<String> get lyricVideoMoodOverride => $composableBuilder(
    column: $table.lyricVideoMoodOverride,
    builder: (column) => column,
  );

  GeneratedColumn<int> get updatedAtMs => $composableBuilder(
    column: $table.updatedAtMs,
    builder: (column) => column,
  );
}

class $$TrackArchiveMetaTableTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $TrackArchiveMetaTableTable,
          TrackArchiveMetaRow,
          $$TrackArchiveMetaTableTableFilterComposer,
          $$TrackArchiveMetaTableTableOrderingComposer,
          $$TrackArchiveMetaTableTableAnnotationComposer,
          $$TrackArchiveMetaTableTableCreateCompanionBuilder,
          $$TrackArchiveMetaTableTableUpdateCompanionBuilder,
          (
            TrackArchiveMetaRow,
            BaseReferences<
              _$AppDatabase,
              $TrackArchiveMetaTableTable,
              TrackArchiveMetaRow
            >,
          ),
          TrackArchiveMetaRow,
          PrefetchHooks Function()
        > {
  $$TrackArchiveMetaTableTableTableManager(
    _$AppDatabase db,
    $TrackArchiveMetaTableTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$TrackArchiveMetaTableTableFilterComposer(
                $db: db,
                $table: table,
              ),
          createOrderingComposer: () =>
              $$TrackArchiveMetaTableTableOrderingComposer(
                $db: db,
                $table: table,
              ),
          createComputedFieldComposer: () =>
              $$TrackArchiveMetaTableTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<String> trackId = const Value.absent(),
                Value<String?> personalNote = const Value.absent(),
                Value<int?> goldenLineIndex = const Value.absent(),
                Value<String?> lyricVideoMoodOverride = const Value.absent(),
                Value<int> updatedAtMs = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => TrackArchiveMetaTableCompanion(
                trackId: trackId,
                personalNote: personalNote,
                goldenLineIndex: goldenLineIndex,
                lyricVideoMoodOverride: lyricVideoMoodOverride,
                updatedAtMs: updatedAtMs,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String trackId,
                Value<String?> personalNote = const Value.absent(),
                Value<int?> goldenLineIndex = const Value.absent(),
                Value<String?> lyricVideoMoodOverride = const Value.absent(),
                required int updatedAtMs,
                Value<int> rowid = const Value.absent(),
              }) => TrackArchiveMetaTableCompanion.insert(
                trackId: trackId,
                personalNote: personalNote,
                goldenLineIndex: goldenLineIndex,
                lyricVideoMoodOverride: lyricVideoMoodOverride,
                updatedAtMs: updatedAtMs,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$TrackArchiveMetaTableTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $TrackArchiveMetaTableTable,
      TrackArchiveMetaRow,
      $$TrackArchiveMetaTableTableFilterComposer,
      $$TrackArchiveMetaTableTableOrderingComposer,
      $$TrackArchiveMetaTableTableAnnotationComposer,
      $$TrackArchiveMetaTableTableCreateCompanionBuilder,
      $$TrackArchiveMetaTableTableUpdateCompanionBuilder,
      (
        TrackArchiveMetaRow,
        BaseReferences<
          _$AppDatabase,
          $TrackArchiveMetaTableTable,
          TrackArchiveMetaRow
        >,
      ),
      TrackArchiveMetaRow,
      PrefetchHooks Function()
    >;

class $AppDatabaseManager {
  final _$AppDatabase _db;
  $AppDatabaseManager(this._db);
  $$TracksTableTableManager get tracks =>
      $$TracksTableTableManager(_db, _db.tracks);
  $$QueueEntriesTableTableManager get queueEntries =>
      $$QueueEntriesTableTableManager(_db, _db.queueEntries);
  $$PlaybackSessionsTableTableManager get playbackSessions =>
      $$PlaybackSessionsTableTableManager(_db, _db.playbackSessions);
  $$LyricsCacheTableTableManager get lyricsCache =>
      $$LyricsCacheTableTableManager(_db, _db.lyricsCache);
  $$ScrobbleOutboxTableTableManager get scrobbleOutbox =>
      $$ScrobbleOutboxTableTableManager(_db, _db.scrobbleOutbox);
  $$TrackEmbeddingsTableTableManager get trackEmbeddings =>
      $$TrackEmbeddingsTableTableManager(_db, _db.trackEmbeddings);
  $$PlaylistsTableTableManager get playlists =>
      $$PlaylistsTableTableManager(_db, _db.playlists);
  $$PlaylistEntriesTableTableManager get playlistEntries =>
      $$PlaylistEntriesTableTableManager(_db, _db.playlistEntries);
  $$InteractionEventsTableTableManager get interactionEvents =>
      $$InteractionEventsTableTableManager(_db, _db.interactionEvents);
  $$AiModelStateTableTableManager get aiModelState =>
      $$AiModelStateTableTableManager(_db, _db.aiModelState);
  $$DeviceDspProfilesTableTableManager get deviceDspProfiles =>
      $$DeviceDspProfilesTableTableManager(_db, _db.deviceDspProfiles);
  $$LayoutConfigsTableTableManager get layoutConfigs =>
      $$LayoutConfigsTableTableManager(_db, _db.layoutConfigs);
  $$InstalledPluginsTableTableManager get installedPlugins =>
      $$InstalledPluginsTableTableManager(_db, _db.installedPlugins);
  $$PluginRepositoriesTableTableManager get pluginRepositories =>
      $$PluginRepositoriesTableTableManager(_db, _db.pluginRepositories);
  $$SmartPlaylistsTableTableManager get smartPlaylists =>
      $$SmartPlaylistsTableTableManager(_db, _db.smartPlaylists);
  $$TrackArchiveMetaTableTableTableManager get trackArchiveMetaTable =>
      $$TrackArchiveMetaTableTableTableManager(_db, _db.trackArchiveMetaTable);
}
