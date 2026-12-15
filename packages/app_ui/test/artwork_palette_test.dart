import 'dart:io';

import 'package:app_ui/src/artwork_palette.dart';
import 'package:app_ui/src/player_controller.dart';
import 'package:core_domain/core_domain.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;

const _fallback = Color(0xFFF59E0B);

Track _track(String id, {required Uri artwork, Uri? thumbnail}) => Track(
  id: id,
  title: 'Track $id',
  artist: 'Artist',
  album: 'Album',
  duration: const Duration(minutes: 3),
  uri: Uri.file('/music/$id.flac'),
  artworkUri: artwork,
  thumbnailUri: thumbnail,
);

void main() {
  group('dominantColorFromPath', () {
    late Directory tempDir;

    setUp(() {
      tempDir = Directory.systemTemp.createTempSync('artwork_palette_test');
    });

    tearDown(() {
      if (tempDir.existsSync()) {
        tempDir.deleteSync(recursive: true);
      }
    });

    test('picks a saturated color from a solid cover', () {
      final image = img.Image(width: 32, height: 32);
      img.fill(image, color: img.ColorRgb8(24, 96, 220));
      final file = File('${tempDir.path}/cover.png')
        ..writeAsBytesSync(img.encodePng(image));

      final argb = dominantColorFromPath(file.path);

      expect(argb, isNotNull);
      final color = Color(argb!);
      expect(color.b, greaterThan(0.5), reason: 'blue channel should dominate');
      expect(color.r, lessThan(0.47));
    });

    test('returns null for a desaturated cover', () {
      final image = img.Image(width: 32, height: 32);
      img.fill(image, color: img.ColorRgb8(128, 128, 128));
      final file = File('${tempDir.path}/gray.png')
        ..writeAsBytesSync(img.encodePng(image));

      expect(dominantColorFromPath(file.path), isNull);
    });

    test('returns null when the file is missing', () {
      expect(
        dominantColorFromPath('${tempDir.path}/definitely-missing.png'),
        isNull,
      );
    });

    test('decodes through a background isolate', () async {
      final image = img.Image(width: 16, height: 16);
      img.fill(image, color: img.ColorRgb8(220, 40, 40));
      final file = File('${tempDir.path}/red.png')
        ..writeAsBytesSync(img.encodePng(image));

      final argb = await extractArtworkColor(file.path);

      expect(argb, isNotNull);
      expect(Color(argb!).r, greaterThan(0.5));
    });
  });

  group('ArtworkPalette', () {
    test('coalesces concurrent decodes and caches by artwork URI', () async {
      var loads = 0;
      final palette = ArtworkPalette(
        loader: (path) async {
          loads++;
          return 0xFF336699;
        },
      );
      final uri = Uri.file('/art/album-cover.jpg');
      final resolved = <Color?>[];

      expect(palette.resolve(uri, onResolved: resolved.add), isNull);
      // A second request while the first decode is in flight must not start
      // another decode.
      expect(palette.resolve(uri), isNull);
      await pumpEventQueue();

      expect(loads, 1);
      expect(palette.isResolved(uri), isTrue);
      expect(palette.cached(uri), const Color(0xFF336699));
      expect(resolved, [const Color(0xFF336699)]);

      // Subsequent resolves are pure cache hits.
      expect(palette.resolve(uri), const Color(0xFF336699));
      await pumpEventQueue();
      expect(loads, 1);
    });

    test('caches misses so an unreadable cover is not retried', () async {
      var loads = 0;
      final palette = ArtworkPalette(
        loader: (path) async {
          loads++;
          return null;
        },
      );
      final uri = Uri.file('/art/missing.jpg');

      palette.resolve(uri);
      await pumpEventQueue();
      expect(palette.resolve(uri), isNull);
      await pumpEventQueue();

      expect(loads, 1);
      expect(palette.isResolved(uri), isTrue);
    });
  });

  group('PlayerController accent colors', () {
    test(
      'samples the thumbnail and shares one color per artwork URI',
      () async {
        final sampledPaths = <String>[];
        final palette = ArtworkPalette(
          loader: (path) async {
            sampledPaths.add(path);
            return 0xFF336699;
          },
        );
        final artwork = Uri.file('/art/album.jpg');
        final thumbnail = Uri.file('/art/thumbs/album_256.jpg');
        final controller = PlayerController(
          tracks: [
            _track('a', artwork: artwork, thumbnail: thumbnail),
            _track('b', artwork: artwork, thumbnail: thumbnail),
          ],
          artworkPalette: palette,
        );
        addTearDown(controller.dispose);

        // First call returns the fallback while the isolate decode runs.
        expect(controller.activeAccentColor(_fallback), _fallback);
        await pumpEventQueue();

        expect(sampledPaths, [thumbnail.toFilePath()]);
        expect(
          controller.activeAccentColor(_fallback),
          const Color(0xFF336699),
        );

        // A different track with the same cover reuses the cached color and
        // never decodes the same artwork twice.
        await controller.playTrack(
          _track('b', artwork: artwork, thumbnail: thumbnail),
        );
        expect(controller.currentTrack?.id, 'b');
        expect(
          controller.activeAccentColor(_fallback),
          const Color(0xFF336699),
        );
        await pumpEventQueue();
        expect(sampledPaths, hasLength(1));
      },
    );
  });
}
