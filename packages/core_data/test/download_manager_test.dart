import 'dart:io';

import 'package:core_data/core_data.dart';
import 'package:core_domain/core_domain.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:test/test.dart';

import 'helpers.dart';

void main() {
  test(
    'DownloadManager streams a resolved stream to disk and imports it',
    () async {
      final db = openMemoryDb();
      addTearDown(db.close);
      final tempDir = Directory.systemTemp.createTempSync('downloads_');
      addTearDown(() => tempDir.deleteSync(recursive: true));

      http.Request? captured;
      final client = MockClient((request) async {
        captured = request;
        return http.Response.bytes(
          List<int>.generate(2048, (i) => i % 256),
          200,
          headers: {'content-length': '2048', 'content-type': 'audio/flac'},
        );
      });

      const track = Track(
        id: 'amazon:track-1',
        sourceId: 'amazon',
        title: 'Paper Light',
        artist: 'Mira Vale',
        album: 'Slow Motion',
        duration: Duration(minutes: 3, seconds: 20),
      );

      final manager = DownloadManager(
        resolveStream: (track) async => ResolvedStream(
          url: Uri.parse('https://cdn.music.test/audio/paper-light.flac'),
          headers: const {'Referer': 'https://music.amazon.test/'},
          codec: 'flac',
          bitrateKbps: 900,
        ),
        libraryRepository: DriftLibraryRepository(db),
        downloadsDir: tempDir,
        httpClient: client,
      );
      addTearDown(manager.dispose);

      final states = <DownloadTaskState>[];
      final sub = manager.states.listen(states.add);
      addTearDown(sub.cancel);

      final result = await manager.download(track);

      expect(result.status, DownloadStatus.completed);
      expect(result.progress, 1.0);
      expect(captured?.headers['Referer'], 'https://music.amazon.test/');

      final expectedFile = File(
        '${tempDir.path}${Platform.pathSeparator}Mira Vale'
        '${Platform.pathSeparator}Slow Motion'
        '${Platform.pathSeparator}Paper Light.flac',
      );
      expect(expectedFile.existsSync(), isTrue);
      expect(File('${expectedFile.path}.part').existsSync(), isFalse);
      expect(expectedFile.lengthSync(), 2048);

      final imported = (await DriftLibraryRepository(db).allTracks())
          .where((t) => t.sourceId == 'local' && t.uri == expectedFile.uri)
          .toList();
      expect(imported, hasLength(1));
      expect(imported.single.title, 'Paper Light');

      expect(states.map((s) => s.status), contains(DownloadStatus.resolving));
      expect(states.map((s) => s.status), contains(DownloadStatus.downloading));
      expect(states.last.status, DownloadStatus.completed);
    },
  );

  test(
    'DownloadManager removes the .part file when the HTTP request fails',
    () async {
      final db = openMemoryDb();
      addTearDown(db.close);
      final tempDir = Directory.systemTemp.createTempSync('downloads_fail_');
      addTearDown(() => tempDir.deleteSync(recursive: true));

      final manager = DownloadManager(
        resolveStream: (track) async =>
            ResolvedStream(url: Uri.parse('https://cdn.music.test/broken.mp3')),
        libraryRepository: DriftLibraryRepository(db),
        downloadsDir: tempDir,
        httpClient: MockClient((_) async => http.Response('Forbidden', 403)),
      );
      addTearDown(manager.dispose);

      const track = Track(
        id: 'amazon:broken',
        sourceId: 'amazon',
        title: 'Broken',
        artist: 'Nobody',
      );

      final result = await manager.download(track);
      expect(result.status, DownloadStatus.failed);
      expect(result.errorMessage, isNotNull);

      final leftovers = tempDir
          .listSync(recursive: true)
          .whereType<File>()
          .where((f) => f.path.endsWith('.part'));
      expect(leftovers, isEmpty);
      expect(await DriftLibraryRepository(db).allTracks(), isEmpty);
    },
  );
}
