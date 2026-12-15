import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forui/forui.dart';

import 'package:app_ui/src/theme/studio_dark_theme.dart';
import 'package:app_ui/src/widgets/track_artwork.dart';

Widget _wrap(Widget child, {double devicePixelRatio = 3}) {
  return MediaQuery(
    data: MediaQueryData(devicePixelRatio: devicePixelRatio),
    child: Directionality(
      textDirection: TextDirection.ltr,
      child: FTheme(data: buildStudioDarkTheme(touch: true), child: child),
    ),
  );
}

void main() {
  testWidgets(
    'decodes artwork at device-pixel resolution with both axes capped',
    (tester) async {
      await tester.pumpWidget(
        _wrap(
          TrackArtwork(
            uri: Uri.file('/tmp/missing-art.png'),
            size: 44,
            borderRadius: 8,
          ),
        ),
      );

      final image = tester.widget<Image>(find.byType(Image));
      final provider = image.image as ResizeImage;
      expect(provider.width, 132);
      expect(provider.height, 132);
      expect(image.filterQuality, FilterQuality.low);
    },
  );

  testWidgets('clamps oversized artwork decoding and keeps medium quality', (
    tester,
  ) async {
    await tester.pumpWidget(
      _wrap(
        TrackArtwork(
          uri: Uri.file('/tmp/missing-art.png'),
          size: 400,
          borderRadius: 16,
        ),
      ),
    );

    final image = tester.widget<Image>(find.byType(Image));
    final provider = image.image as ResizeImage;
    expect(provider.width, 384);
    expect(provider.height, 384);
    expect(image.filterQuality, FilterQuality.medium);
  });

  testWidgets(
    'prefers thumbnail for small surfaces and full art for large surfaces',
    (tester) async {
      await tester.pumpWidget(
        _wrap(
          const Column(
            children: [TrackArtwork(uri: null, thumbnailUri: null, size: 44)],
          ),
        ),
      );

      await tester.pumpWidget(
        _wrap(
          TrackArtwork(
            uri: Uri.file('/tmp/full-art.png'),
            thumbnailUri: Uri.file('/tmp/thumb-art.png'),
            size: 44,
          ),
        ),
      );
      var image = tester.widget<Image>(find.byType(Image));
      expect((image.image as ResizeImage).imageProvider, isA<FileImage>());
      expect(
        ((image.image as ResizeImage).imageProvider as FileImage).file.path,
        '/tmp/thumb-art.png',
      );

      await tester.pumpWidget(
        _wrap(
          TrackArtwork(
            uri: Uri.file('/tmp/full-art.png'),
            thumbnailUri: Uri.file('/tmp/thumb-art.png'),
            size: 320,
          ),
        ),
      );
      image = tester.widget<Image>(find.byType(Image).first);
      expect(
        ((image.image as ResizeImage).imageProvider as FileImage).file.path,
        '/tmp/full-art.png',
      );
    },
  );
}
