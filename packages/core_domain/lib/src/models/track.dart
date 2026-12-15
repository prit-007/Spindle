/// A playable media item, independent of its source.
final class Track {
  /// Creates a track.
  const Track({
    required this.id,
    required this.title,
    required this.artist,
    this.album,
    this.composer,
    this.genre,
    this.year,
    this.trackNumber,
    this.discNumber,
    this.bitrate,
    this.sampleRate,
    this.format,
    this.isrc,
    this.duration = Duration.zero,
    this.sourceId = 'local',
    this.uri,
    this.streamHeaders = const {},
    this.artworkUri,
    this.thumbnailUri,
    this.dominantColor,
    this.secondaryColor,
    this.waveformPeaks,
    this.isExplicit = false,
    this.isLiveStream = false,
  });

  /// Stable id within [sourceId].
  final String id;

  /// Track title.
  final String title;

  /// Track artist.
  final String artist;

  /// Album name, when known.
  final String? album;

  /// Composer, when known.
  final String? composer;

  /// Genre, when known.
  final String? genre;

  /// Release year, when known.
  final int? year;

  /// Track number within the album/disc, when known.
  final int? trackNumber;

  /// Disc number within the release, when known.
  final int? discNumber;

  /// Audio bitrate in kbps, when known.
  final int? bitrate;

  /// Sample rate in Hz, when known.
  final int? sampleRate;

  /// Container/codec format, when known (e.g. `flac`, `mp3`, `opus`).
  final String? format;

  /// International Standard Recording Code, when known.
  final String? isrc;

  /// Total duration, when known.
  final Duration duration;

  /// Source plugin id, e.g. `local` or `opensubsonic`.
  final String sourceId;

  /// Local file or remote stream location, when resolved.
  final Uri? uri;

  /// Optional HTTP request headers for remote streams (e.g. User-Agent, Referer).
  final Map<String, String> streamHeaders;

  /// Artwork location, when known.
  final Uri? artworkUri;

  /// Small cached artwork thumbnail (preferred for lists/mini-player).
  final Uri? thumbnailUri;

  /// Dominant ARGB color (`0xFFRRGGBB`) extracted from the artwork, when known.
  final int? dominantColor;

  /// Secondary ARGB color (`0xFFRRGGBB`) extracted from the artwork, when known.
  final int? secondaryColor;

  /// Normalized RMS amplitude peaks (`0.0..1.0`) for the waveform seekbar.
  final List<double>? waveformPeaks;

  /// Whether the track is marked explicit.
  final bool isExplicit;

  /// Whether this is an infinite-duration live radio broadcast.
  final bool isLiveStream;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is Track && other.id == id && other.sourceId == sourceId;

  @override
  int get hashCode => Object.hash(id, sourceId);

  /// Returns a copy with selected fields replaced.
  Track copyWith({
    String? id,
    String? title,
    String? artist,
    Object? album = _sentinel,
    Object? composer = _sentinel,
    Object? genre = _sentinel,
    Object? year = _sentinel,
    Object? trackNumber = _sentinel,
    Object? discNumber = _sentinel,
    Object? bitrate = _sentinel,
    Object? sampleRate = _sentinel,
    Object? format = _sentinel,
    Object? isrc = _sentinel,
    Duration? duration,
    String? sourceId,
    Object? uri = _sentinel,
    Map<String, String>? streamHeaders,
    Object? artworkUri = _sentinel,
    Object? thumbnailUri = _sentinel,
    Object? dominantColor = _sentinel,
    Object? secondaryColor = _sentinel,
    Object? waveformPeaks = _sentinel,
    bool? isExplicit,
    bool? isLiveStream,
  }) {
    return Track(
      id: id ?? this.id,
      title: title ?? this.title,
      artist: artist ?? this.artist,
      album: identical(album, _sentinel) ? this.album : album as String?,
      composer: identical(composer, _sentinel)
          ? this.composer
          : composer as String?,
      genre: identical(genre, _sentinel) ? this.genre : genre as String?,
      year: identical(year, _sentinel) ? this.year : year as int?,
      trackNumber: identical(trackNumber, _sentinel)
          ? this.trackNumber
          : trackNumber as int?,
      discNumber: identical(discNumber, _sentinel)
          ? this.discNumber
          : discNumber as int?,
      bitrate: identical(bitrate, _sentinel) ? this.bitrate : bitrate as int?,
      sampleRate: identical(sampleRate, _sentinel)
          ? this.sampleRate
          : sampleRate as int?,
      format: identical(format, _sentinel) ? this.format : format as String?,
      isrc: identical(isrc, _sentinel) ? this.isrc : isrc as String?,
      duration: duration ?? this.duration,
      sourceId: sourceId ?? this.sourceId,
      uri: identical(uri, _sentinel) ? this.uri : uri as Uri?,
      streamHeaders: streamHeaders ?? this.streamHeaders,
      artworkUri: identical(artworkUri, _sentinel)
          ? this.artworkUri
          : artworkUri as Uri?,
      thumbnailUri: identical(thumbnailUri, _sentinel)
          ? this.thumbnailUri
          : thumbnailUri as Uri?,
      dominantColor: identical(dominantColor, _sentinel)
          ? this.dominantColor
          : dominantColor as int?,
      secondaryColor: identical(secondaryColor, _sentinel)
          ? this.secondaryColor
          : secondaryColor as int?,
      waveformPeaks: identical(waveformPeaks, _sentinel)
          ? this.waveformPeaks
          : waveformPeaks as List<double>?,
      isExplicit: isExplicit ?? this.isExplicit,
      isLiveStream: isLiveStream ?? this.isLiveStream,
    );
  }

  @override
  String toString() => 'Track($sourceId:$id, $title)';
}

const Object _sentinel = Object();
