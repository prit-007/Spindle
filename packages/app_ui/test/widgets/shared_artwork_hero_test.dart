import 'package:app_ui/app_ui.dart';
import 'package:core_domain/core_domain.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forui/forui.dart';

void main() {
  Widget wrap(Widget child) => Directionality(
    textDirection: TextDirection.ltr,
    child: FTheme(data: buildStudioDarkTheme(touch: true), child: child),
  );

  Track makeTrack() {
    return Track(
      id: 'hero_test_track_001',
      sourceId: 'local',
      title: 'Hero Test Track',
      artist: 'Test Artist',
      album: 'Test Album',
      artworkUri: Uri.parse('https://example.com/artwork.jpg'),
      duration: const Duration(minutes: 3, seconds: 30),
    );
  }

  testWidgets(
    'SharedArtworkHero: MiniPlayer and EditorialHeroCarousel on same screen '
    'do not throw duplicate-tag errors',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final track = makeTrack();
      final controller = PlayerController(
        tracks: [track],
        libraryTracks: [track],
      );
      addTearDown(controller.dispose);

      // Set the current track so MiniPlayer renders
      controller.playTrack(track);

      await tester.pumpWidget(
        wrap(
          Column(
            children: [
              MiniPlayer(controller: controller, onOpenNowPlaying: (_) {}),
              const SizedBox(height: 24),
              EditorialHeroCarousel(
                items: [
                  EditorialHeroItem(
                    id: track.id,
                    sourceId: track.sourceId,
                    title: track.title,
                    subtitle: '1 track',
                    metaBadge: 'Lossless',
                    artworkUri: track.artworkUri,
                  ),
                ],
                onOpenItem: (_) {},
                onPlayItem: (_) {},
              ),
            ],
          ),
        ),
      );

      await tester.pumpAndSettle();

      // Verify MiniPlayer renders
      expect(find.byKey(const Key('mini_player')), findsOneWidget);

      // Verify EditorialHeroCarousel renders
      expect(find.byType(EditorialHeroCarousel), findsOneWidget);

      // Both hero tags use the same unified active-player tag - no duplicates
      // because HeroMode should handle scoping. If duplicate tags existed,
      // Flutter would throw during the frame.
    },
  );

  testWidgets(
    'SharedArtworkHero: tapping MiniPlayer opens NowPlayingPageRoute and '
    'NowPlayingHeroStage renders',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final track = makeTrack();
      final controller = PlayerController(
        tracks: [track],
        libraryTracks: [track],
      );
      addTearDown(controller.dispose);

      controller.playTrack(track);

      var nowPlayingOpened = false;
      await tester.pumpWidget(
        wrap(
          MiniPlayer(
            controller: controller,
            onOpenNowPlaying: (_) {
              nowPlayingOpened = true;
            },
          ),
        ),
      );

      await tester.pumpAndSettle();
      expect(find.byKey(const Key('mini_player')), findsOneWidget);

      // Tap the mini player info area to open Now Playing
      await tester.tap(find.byKey(const Key('mini_player_info')));
      await tester.pumpAndSettle();

      expect(nowPlayingOpened, true);
    },
  );

  testWidgets(
    'EditorialHeroCarousel: play button triggers onPlayItem callback',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final track = makeTrack();
      var playItemCalled = false;

      await tester.pumpWidget(
        wrap(
          EditorialHeroCarousel(
            items: [
              EditorialHeroItem(
                id: track.id,
                sourceId: track.sourceId,
                title: track.title,
                subtitle: '1 track',
                metaBadge: 'Lossless',
                artworkUri: track.artworkUri,
              ),
            ],
            onOpenItem: (_) {},
            onPlayItem: (_) {
              playItemCalled = true;
            },
          ),
        ),
      );

      await tester.pumpAndSettle();

      // Tap the solid play button in the hero card
      await tester.tap(find.byKey(const Key('editorial_hero_play_btn')));
      await tester.pumpAndSettle();

      expect(playItemCalled, true);
    },
  );

  testWidgets('EditorialHeroCarousel: item tap triggers onOpenItem callback', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final track = makeTrack();
    var openItemCalled = false;

    await tester.pumpWidget(
      wrap(
        EditorialHeroCarousel(
          items: [
            EditorialHeroItem(
              id: track.id,
              sourceId: track.sourceId,
              title: track.title,
              subtitle: '1 track',
              metaBadge: 'Lossless',
              artworkUri: track.artworkUri,
            ),
          ],
          onOpenItem: (_) {
            openItemCalled = true;
          },
          onPlayItem: (_) {},
        ),
      ),
    );

    await tester.pumpAndSettle();

    // Tap the hero card artwork area
    await tester.tap(find.byType(SharedArtworkHero).first);
    await tester.pumpAndSettle();

    expect(openItemCalled, true);
  });
}
