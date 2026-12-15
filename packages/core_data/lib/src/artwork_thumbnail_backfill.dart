import 'dart:developer' as developer;
import 'dart:io';

import 'package:drift/drift.dart';

import 'database.dart';
import 'thumbnail_cache.dart';

/// Generates deduplicated 256x256 thumbnails for local tracks missing one.
final class ArtworkThumbnailBackfill {
  ArtworkThumbnailBackfill(this._db, this._cache);

  final AppDatabase _db;
  final ThumbnailCache _cache;

  Future<int> backfillMissing({int limit = 500}) async {
    final rows =
        await (_db.select(_db.tracks)
              ..where((t) => t.thumbnailUri.isNull() & t.artworkUri.isNotNull())
              ..limit(limit))
            .get();
    var updated = 0;
    for (final row in rows) {
      final art = row.artworkUri;
      if (art == null) continue;
      final uri = Uri.tryParse(art);
      if (uri == null || uri.scheme != 'file') continue;
      try {
        final bytes = await File.fromUri(uri).readAsBytes();
        final thumb = await _cache.putIfAbsent(Uint8List.fromList(bytes));
        if (thumb == null) continue;
        await (_db.update(_db.tracks)..where((t) => t.id.equals(row.id))).write(
          TracksCompanion(thumbnailUri: Value(thumb.toString())),
        );
        updated++;
      } catch (error) {
        // Ignore unreadable artwork; keep scan/index flow resilient.
        developer.log(
          'thumbnail backfill: skipping track "${row.id}": $error',
          name: 'core_data',
          level: 500, // DEBUG
        );
      }
    }
    return updated;
  }
}
