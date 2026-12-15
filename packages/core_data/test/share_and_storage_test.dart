import 'dart:io';

import 'package:core_data/core_data.dart';
import 'package:core_domain/core_domain.dart';
import 'package:test/test.dart';

void main() {
  test(
    'PlaylistShareCodec round-trips playlist metadata and ISRCs via Zlib',
    () {
      final playlist = Playlist(
        id: 'pl-1',
        name: 'Late Night Hi-Res',
        createdAt: DateTime.utc(2026, 1, 1),
      );
      const tracks = [
        Track(
          id: 't1',
          title: 'Midnight Signal',
          artist: 'Aurora',
          album: 'Phase',
          duration: Duration(minutes: 4, seconds: 12),
          isrc: 'USRC12345678',
        ),
        Track(
          id: 't2',
          title: 'Glass City',
          artist: 'Kite Theory',
          duration: Duration(minutes: 3, seconds: 50),
        ),
      ];

      final encoded = PlaylistShareCodec.encode(
        playlist: playlist,
        tracks: tracks,
      );
      expect(encoded, startsWith('mplay://playlist/'));

      final decoded = PlaylistShareCodec.decode(encoded);
      expect(decoded.name, 'Late Night Hi-Res');
      expect(decoded.tracks, hasLength(2));
      expect(decoded.tracks[0].isrc, 'USRC12345678');
      expect(
        decoded.tracks[0].duration,
        const Duration(minutes: 4, seconds: 12),
      );
      expect(decoded.tracks[1].title, 'Glass City');
    },
  );

  test(
    'StorageAnalyzer reports breakdown and cleans orphaned cache blobs',
    () async {
      final root = Directory.systemTemp.createTempSync('storage_analyzer_');
      addTearDown(() => root.deleteSync(recursive: true));

      final libDir = Directory('${root.path}/library')..createSync();
      final streamDir = Directory('${root.path}/streams')..createSync();
      final artDir = Directory('${root.path}/artwork')..createSync();

      File('${libDir.path}/song.flac').writeAsBytesSync(List.filled(100, 1));
      File('${streamDir.path}/keep_id.aac')
          .writeAsBytesSync(List.filled(40, 2));
      File('${streamDir.path}/orphan_1.aac')
          .writeAsBytesSync(List.filled(60, 3));
      File('${artDir.path}/orphan_art.jpg')
          .writeAsBytesSync(List.filled(25, 4));

      final report = await StorageAnalyzer.analyze(
        libraryDir: libDir,
        streamCacheDir: streamDir,
        artworkCacheDir: artDir,
        activeCacheKeys: const {'keep_id'},
      );

      expect(report.libraryBytes, 100);
      expect(report.streamCacheBytes, 100);
      expect(report.artworkCacheBytes, 25);
      expect(report.orphanBytes, 85);
      expect(report.orphanPaths, hasLength(2));

      final freed = await StorageAnalyzer.cleanOrphans(report);
      expect(freed, 85);
      expect(File('${streamDir.path}/keep_id.aac').existsSync(), isTrue);
      expect(File('${streamDir.path}/orphan_1.aac').existsSync(), isFalse);
      expect(File('${artDir.path}/orphan_art.jpg').existsSync(), isFalse);
    },
  );
}
