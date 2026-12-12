import 'package:core_domain/core_domain.dart';
import 'package:drift/drift.dart';

import 'database.dart';

extension TrackRowX on TrackRow {
  Track toDomain() => Track(
    id: id,
    sourceId: sourceId,
    title: title,
    artist: artist,
    album: album,
    composer: composer,
    genre: genre,
    year: year,
    trackNumber: trackNumber,
    discNumber: discNumber,
    bitrate: bitrate,
    sampleRate: sampleRate,
    format: format,
    duration: Duration(milliseconds: durationMs),
    uri: uri == null ? null : Uri.parse(uri!),
    artworkUri: artworkUri == null ? null : Uri.parse(artworkUri!),
    thumbnailUri: thumbnailUri == null ? null : Uri.parse(thumbnailUri!),
    dominantColor: dominantColor,
    secondaryColor: secondaryColor,
    waveformPeaks: waveformPeaks == null
        ? null
        : [for (final byte in waveformPeaks!) byte / 255.0],
    isExplicit: isExplicit,
  );
}

TracksCompanion trackCompanion(Track track) => TracksCompanion.insert(
  id: track.id,
  sourceId: Value(track.sourceId),
  uri: Value(track.uri?.toString()),
  title: track.title,
  artist: Value(track.artist),
  album: Value(track.album),
  composer: Value(track.composer),
  genre: Value(track.genre),
  year: Value(track.year),
  trackNumber: Value(track.trackNumber),
  discNumber: Value(track.discNumber),
  bitrate: Value(track.bitrate),
  sampleRate: Value(track.sampleRate),
  format: Value(track.format),
  durationMs: Value(track.duration.inMilliseconds),
  artworkUri: Value(track.artworkUri?.toString()),
  thumbnailUri: Value(track.thumbnailUri?.toString()),
  dominantColor: Value(track.dominantColor),
  secondaryColor: track.secondaryColor == null
      ? const Value.absent()
      : Value(track.secondaryColor),
  waveformPeaks: track.waveformPeaks == null
      ? const Value.absent()
      : Value(
          Uint8List.fromList([
            for (final peak in track.waveformPeaks!)
              (peak.clamp(0.0, 1.0) * 255).round(),
          ]),
        ),
  isExplicit: Value(track.isExplicit),
);

extension PlaylistRowX on PlaylistRow {
  Playlist toDomain() => Playlist(
        id: id,
        name: name,
        tracks: const [],
        createdAt: createdAtMs == null ? null : DateTime.fromMillisecondsSinceEpoch(createdAtMs!),
        updatedAt: updatedAtMs == null ? null : DateTime.fromMillisecondsSinceEpoch(updatedAtMs!),
      );
}

PlaylistsCompanion playlistCompanion({
  required String id,
  required String name,
  DateTime? createdAt,
  DateTime? updatedAt,
}) =>
    PlaylistsCompanion.insert(
      id: id,
      name: name,
      createdAtMs: Value(createdAt?.millisecondsSinceEpoch),
      updatedAtMs: Value(updatedAt?.millisecondsSinceEpoch),
    );

PlaylistEntriesCompanion playlistEntryCompanion({
  required String playlistId,
  required String trackId,
  required int positionIndex,
}) =>
    PlaylistEntriesCompanion.insert(
      playlistId: playlistId,
      trackId: trackId,
      positionIndex: positionIndex,
    );
