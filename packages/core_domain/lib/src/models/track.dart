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

  @override
  String toString() => 'Track($sourceId:$id, $title)';
}
