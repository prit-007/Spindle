import 'dart:io';

import 'package:core_data/core_data.dart';
import 'package:core_domain/core_domain.dart';
import 'package:test/test.dart';

void main() {
  test('PlaylistCodec round-trips M3U8 and XSPF with relative paths', () {
    final playlist = Playlist(
      id: 'pl-1',
      name: 'Road Trip',
      tracks: [
        Track(
          id: 't1',
          title: 'Night Drive',
          artist: 'Aurora',
          album: 'Neon',
          duration: const Duration(seconds: 210),
          uri: Uri.file('/music/Synth/NightDrive.flac'),
        ),
      ],
    );

    final m3u8 = PlaylistCodec.toM3u8(playlist, baseDir: '/music');
    expect(m3u8, contains('#EXTM3U'));
    expect(m3u8, contains('Synth/NightDrive.flac'));

    final parsedM3u8 = PlaylistCodec.parseM3u8(m3u8, baseDir: '/music');
    expect(parsedM3u8, hasLength(1));
    expect(parsedM3u8.first.title, 'Night Drive');
    expect(parsedM3u8.first.artist, 'Aurora');
    expect(parsedM3u8.first.uri?.toFilePath(), '/music/Synth/NightDrive.flac');

    final xspf = PlaylistCodec.toXspf(playlist, baseDir: '/music');
    expect(xspf, contains('<playlist version="1"'));
    expect(xspf, contains('<location>Synth/NightDrive.flac</location>'));

    final parsedXspf = PlaylistCodec.parseXspf(xspf, baseDir: '/music');
    expect(parsedXspf, hasLength(1));
    expect(parsedXspf.first.title, 'Night Drive');
    expect(parsedXspf.first.album, 'Neon');
    expect(parsedXspf.first.duration, const Duration(seconds: 210));
  });

  test(
    'LibraryFolderWatcher debounces audio file events and ignores non-audio',
    () async {
      expect(LibraryFolderWatcher.isAudioPath('/music/song.flac'), isTrue);
      expect(LibraryFolderWatcher.isAudioPath('/music/cover.jpg'), isFalse);

      final dir = await Directory.systemTemp.createTemp('music_watcher_test_');
      addTearDown(() => dir.delete(recursive: true));

      var triggers = 0;
      final watcher = LibraryFolderWatcher(
        debounce: const Duration(milliseconds: 80),
        onChange: () async {
          triggers++;
        },
      );
      watcher.start(dir.path);
      expect(watcher.isWatching, isTrue);

      await File('${dir.path}/notes.txt').writeAsString('ignore me');
      await Future<void>.delayed(const Duration(milliseconds: 140));
      expect(triggers, 0);

      await File('${dir.path}/track.flac').writeAsBytes([1, 2, 3, 4]);
      await Future<void>.delayed(const Duration(milliseconds: 220));
      expect(triggers, greaterThanOrEqualTo(1));

      watcher.stop();
      expect(watcher.isWatching, isFalse);
    },
  );
}
