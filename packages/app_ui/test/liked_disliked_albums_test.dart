import 'package:app_ui/app_ui.dart';
import 'package:app_ui/src/screens/album_view.dart';
import 'package:core_domain/core_domain.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forui/forui.dart';
import 'package:material_ui/material_ui.dart' show MaterialApp;

void main() {
  testWidgets(
    'LibraryView Albums tab shows Liked Songs and Disliked Tracks albums and AlbumView supports album like/dislike',
    (tester) async {
      tester.view.physicalSize = const Size(1000, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final t1 = Track(
        id: 't1',
        title: 'Liked Song',
        artist: 'Artist A',
        album: 'Album Alpha',
        duration: const Duration(minutes: 3),
        uri: Uri.parse('file:///music/t1.flac'),
      );
      final t2 = Track(
        id: 't2',
        title: 'Disliked Song',
        artist: 'Artist B',
        album: 'Album Beta',
        duration: const Duration(minutes: 3),
        uri: Uri.parse('file:///music/t2.flac'),
      );
      final controller = PlayerController(libraryTracks: [t1, t2]);
      addTearDown(controller.dispose);

      controller.toggleFavorite(t1);
      controller.dontRecommendTrack(t2);

      expect(controller.likedTracks.map((t) => t.id), ['t1']);
      expect(controller.dislikedTracks.map((t) => t.id), ['t2']);

      await tester.pumpWidget(
        FTheme(
          data: buildStudioDarkTheme(touch: false),
          child: MaterialApp(
            home: LibraryView(
              controller: controller,
              onOpenAlbum: (_, _, [_]) {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Albums'));
      await tester.pumpAndSettle();

      expect(find.text('Liked Songs'), findsOneWidget);
      expect(find.text('Disliked Tracks'), findsOneWidget);

      await tester.pumpWidget(
        FTheme(
          data: buildStudioDarkTheme(touch: false),
          child: MaterialApp(
            home: AlbumView(
              controller: controller,
              albumTitle: 'Album Alpha',
              tracks: [t1],
              onBack: () {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('album_like_btn')));
      await tester.pumpAndSettle();
      expect(controller.isAlbumLiked('Album Alpha'), isTrue);

      await tester.tap(find.byKey(const Key('album_dislike_btn')));
      await tester.pumpAndSettle();
      expect(controller.isAlbumDisliked('Album Alpha'), isTrue);
    },
  );
}
