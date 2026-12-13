import 'dart:developer' as developer;

import 'package:core_domain/core_domain.dart';

import 'lrclib_client.dart';
import 'lyrics_waterfall.dart';

/// Progress/result summary for a batch online lyrics fetch.
typedef LyricsBackfillProgress = void Function(int done, int total, int found);

/// Scans library tracks missing cached/local lyrics and fetches them online via
/// [LyricsWaterfall], caching hits and negative misses in [LyricsRepository].
final class LyricsBackfillService {
  const LyricsBackfillService({
    required this.waterfall,
    required this.lrclibClient,
    required this.repository,
  });

  final LyricsWaterfall waterfall;
  final LrclibClient lrclibClient;
  final LyricsRepository repository;

  /// Fetches online lyrics for all [tracks] that do not already have cached lyrics.
  Future<({int total, int found})> backfillMissing(
    List<Track> tracks, {
    LyricsBackfillProgress? onProgress,
  }) async {
    var done = 0;
    var found = 0;
    final total = tracks.length;
    for (final track in tracks) {
      try {
        final existing = await repository.read(track);
        if (existing != null) {
          found++;
        } else {
          final fetched = await waterfall.fetch(track);
          if (fetched != null) {
            await repository.write(track, fetched);
            found++;
          } else {
            await repository.writeMiss(track, at: DateTime.now().toUtc());
          }
        }
      } on Object catch (error) {
        // Skip failing tracks so one network/IO error doesn't abort the
        // batch; log so systematic failures are discoverable.
        developer.log(
          'lyrics backfill: track failed: $error',
          name: 'audio_engine',
          level: 900, // WARNING
        );
      }
      done++;
      onProgress?.call(done, total, found);
    }
    return (total: total, found: found);
  }

  /// Manually queries LRCLIB with [customTitle] / [customArtist] and caches any match
  /// under [track] so subsequent plays load instantaneously.
  Future<LyricsPayload?> searchAndCache(
    Track track, {
    required String customTitle,
    String? customArtist,
  }) async {
    final payload = await lrclibClient.searchCustom(
      customTitle,
      artist: customArtist,
    );
    if (payload != null) {
      await repository.write(track, payload);
    }
    return payload;
  }
}
