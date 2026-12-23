import 'dart:io';

import 'package:core_data/core_data.dart';
import 'package:test/test.dart';

void main() {
  group('resolveDefaultMusicDirectories', () {
    test('uses MUSIC_LIBRARY_ROOT env override when provided', () {
      final dirs = resolveDefaultMusicDirectories(
        envOverride: '/mnt/music',
        homeDir: '/home/alice',
        isLinux: true,
      );
      expect(dirs, ['/mnt/music']);
    });

    test('parses XDG_MUSIC_DIR with \$HOME expansion on Linux', () {
      final dirs = resolveDefaultMusicDirectories(
        homeDir: '/home/alice',
        xdgConfigText:
            'XDG_DESKTOP_DIR="\$HOME/Desktop"\nXDG_MUSIC_DIR="\$HOME/Audio"\n',
        isLinux: true,
      );
      expect(dirs, ['/home/alice/Audio']);
    });

    test('falls back to \$HOME/Music on Linux and macOS', () {
      expect(
        resolveDefaultMusicDirectories(homeDir: '/home/alice', isLinux: true),
        ['/home/alice/Music'],
      );
      expect(
        resolveDefaultMusicDirectories(homeDir: '/Users/alice', isMacOS: true),
        ['/Users/alice/Music'],
      );
    });

    test('uses %USERPROFILE%\\Music on Windows', () {
      expect(
        resolveDefaultMusicDirectories(
          homeDir: r'C:\Users\Alice',
          isWindows: true,
        ),
        [r'C:\Users\Alice\Music'],
      );
    });
  });

  group('scanDirectory desktop resilience', () {
    test('populates uppercase format and skips non-audio files', () async {
      final temp = await Directory.systemTemp.createTemp('music_scan_test_');
      addTearDown(() => temp.delete(recursive: true));

      await File('${temp.path}/track.flac').writeAsBytes(const [1, 2, 3]);
      await File('${temp.path}/notes.txt').writeAsString('ignore me');
      final sub = await Directory('${temp.path}/album').create();
      await File('${sub.path}/song.mp3').writeAsBytes(const [4, 5, 6]);

      final collected = <Map<String, dynamic>>[];
      await scanDirectory(temp.path, onBatch: collected.addAll);

      expect(collected, hasLength(2));
      final formats = collected.map((m) => m['format']).toSet();
      expect(formats, {'FLAC', 'MP3'});
    });

    test('scanDirectories deduplicates overlapping roots', () async {
      final temp = await Directory.systemTemp.createTemp('music_scan_multi_');
      addTearDown(() => temp.delete(recursive: true));

      await File('${temp.path}/one.opus').writeAsBytes(const [7, 8]);

      final collected = <Map<String, dynamic>>[];
      await scanDirectories([temp.path, temp.path], onBatch: collected.addAll);

      expect(collected, hasLength(1));
      expect(collected.single['format'], 'OPUS');
    });
  });
}
