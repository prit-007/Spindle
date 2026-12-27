import 'package:app_ui/app_ui.dart';
import 'package:core_domain/core_domain.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forui/forui.dart';

List<Track> _sampleTracks() => [
  Track(
    id: 't1',
    title: 'Midnight Vinyl',
    artist: 'A.R. Rahman',
    album: 'Studio Sessions',
    duration: const Duration(minutes: 4, seconds: 12),
    trackNumber: 2,
    year: 2024,
    format: 'flac',
    sampleRate: 96000,
    uri: Uri.parse('file:///music/t1.flac'),
  ),
  Track(
    id: 't2',
    title: 'Paper Sleeve',
    artist: 'Nils Frahm',
    album: 'Spaces',
    duration: const Duration(minutes: 5, seconds: 30),
    trackNumber: 3,
    year: 2023,
    format: 'opus',
    uri: Uri.parse('file:///music/t2.opus'),
  ),
];

Widget _wrap(
  Widget child, {
  Size size = const Size(390, 844),
  EdgeInsets padding = EdgeInsets.zero,
}) {
  return MediaQuery(
    data: MediaQueryData(size: size, padding: padding),
    child: FTheme(
      data: buildStudioDarkTheme(touch: true),
      child: Directionality(textDirection: TextDirection.ltr, child: child),
    ),
  );
}

void main() {
  testWidgets(
    'NowPlayingView portrait cycles All OFF -> Lyrics ON -> Queue ON -> Info ON -> All OFF without overflow',
    (tester) async {
      for (final size in const [Size(390, 844), Size(360, 640)]) {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final controller = PlayerController(libraryTracks: _sampleTracks());
        await controller.playTracks(_sampleTracks(), startIndex: 0);
        addTearDown(controller.dispose);

        await tester.pumpWidget(
          _wrap(NowPlayingView(controller: controller), size: size),
        );
        await tester.pump(const Duration(milliseconds: 500));

        // All OFF (Pure Poster)
        expect(find.byType(JewelCaseDiscStage), findsOneWidget);
        expect(find.byKey(const Key('np_toggle_lyrics')), findsOneWidget);
        expect(find.byKey(const Key('np_toggle_queue')), findsOneWidget);
        expect(find.byKey(const Key('np_toggle_info')), findsOneWidget);
        expect(find.byType(BackInlayCard), findsNothing);
        expect(find.byType(CdSpineQueuePanel), findsNothing);

        // Lyrics ON -> docks compact tray header
        await tester.tap(find.byKey(const Key('np_toggle_lyrics')));
        await tester.pump(const Duration(milliseconds: 500));
        expect(find.byKey(const Key('np_compact_tray_header')), findsOneWidget);

        // Queue ON -> replaces Lyrics with CdSpineQueuePanel
        await tester.tap(find.byKey(const Key('np_toggle_queue')));
        await tester.pump(const Duration(milliseconds: 500));
        expect(find.byType(CdSpineQueuePanel), findsOneWidget);
        expect(find.byKey(const Key('np_compact_tray_header')), findsOneWidget);

        // Info ON -> flips full jewel case to BackInlayCard
        await tester.tap(find.byKey(const Key('np_toggle_info')));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 600));
        expect(find.byType(BackInlayCard), findsOneWidget);

        // Tap Info again -> back to All OFF (Pure Poster)
        await tester.tap(find.byKey(const Key('np_toggle_info')));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 600));
        expect(find.byType(BackInlayCard), findsNothing);
        expect(find.byType(CdSpineQueuePanel), findsNothing);
        expect(find.byType(JewelCaseDiscStage), findsOneWidget);
      }
    },
  );

  testWidgets(
    'NowPlayingView mobile landscape with cutout insets & desktop 1440x900 dual-slot mode render cleanly',
    (tester) async {
      // Mobile landscape with notch/cutout insets
      const landscapeSize = Size(844, 390);
      tester.view.physicalSize = landscapeSize;
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final controller = PlayerController(libraryTracks: _sampleTracks());
      await controller.playTracks(_sampleTracks(), startIndex: 0);
      addTearDown(controller.dispose);

      await tester.pumpWidget(
        _wrap(
          NowPlayingView(controller: controller),
          size: landscapeSize,
          padding: const EdgeInsets.only(left: 44, bottom: 20),
        ),
      );
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.byType(JewelCaseDiscStage), findsOneWidget);

      await tester.tap(find.byKey(const Key('np_toggle_info')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));
      expect(find.byType(BackInlayCard), findsOneWidget);
      expect(tester.takeException(), isNull);

      // Desktop 1440x900 dual-slot mode (Lyrics + Queue simultaneously)
      const desktopSize = Size(1440, 900);
      tester.view.physicalSize = desktopSize;
      await tester.pumpWidget(
        _wrap(NowPlayingView(controller: controller), size: desktopSize),
      );
      await tester.pump(const Duration(milliseconds: 500));

      await tester.tap(find.byKey(const Key('np_toggle_lyrics')));
      await tester.pump(const Duration(milliseconds: 500));
      await tester.tap(find.byKey(const Key('np_toggle_queue')));
      await tester.pump(const Duration(milliseconds: 500));

      expect(find.byType(CdSpineQueuePanel), findsOneWidget);
      expect(find.byType(JewelCaseDiscStage), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'EditorialColorPalette guards bright pastel luminance for >= 4.5:1 WCAG contrast',
    (tester) async {
      final guarded = EditorialColorPalette.guardLuminance(
        baseColor: const Color(0xFFFFFFFF),
        bloomColor: const Color(0xFFF8E8EE),
        activeLyricColor: const Color(0xFFFFF5CC),
      );

      expect(guarded.baseColor.computeLuminance(), lessThan(0.25));
      expect(guarded.bloomColor.computeLuminance(), lessThan(0.30));
      expect(
        NowPlayingPalette.contrastRatio(
          const Color(0xFFFFFFFF),
          guarded.baseColor,
        ),
        greaterThanOrEqualTo(4.5),
      );
      expect(
        NowPlayingPalette.contrastRatio(
          guarded.activeLyricColor,
          guarded.baseColor,
        ),
        greaterThanOrEqualTo(4.5),
      );
    },
  );

  testWidgets(
    'JewelCaseDiscStage supports tap play/pause, double-tap favorite, and horizontal flick next/prev',
    (tester) async {
      const size = Size(390, 844);
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final controller = PlayerController(libraryTracks: _sampleTracks());
      await controller.playTracks(_sampleTracks(), startIndex: 0);
      addTearDown(controller.dispose);

      await tester.pumpWidget(
        _wrap(NowPlayingView(controller: controller), size: size),
      );
      await tester.pump(const Duration(milliseconds: 500));

      final discFinder = find.byType(JewelCaseDiscStage);
      expect(discFinder, findsOneWidget);

      // Tap disc -> pause / play toggle
      final wasPlaying = controller.isPlaying;
      await tester.tap(discFinder);
      await tester.pump(const Duration(milliseconds: 350));
      expect(controller.isPlaying, isNot(wasPlaying));

      // Double-tap hub center -> toggle favorite
      await tester.tap(discFinder);
      await tester.pump(const Duration(milliseconds: 40));
      await tester.tap(discFinder);
      await tester.pump(const Duration(milliseconds: 500));
      expect(controller.isFavorite('t1'), isTrue);

      // Horizontal flick left -> next track
      await tester.fling(discFinder, const Offset(-260, 0), 1200);
      await tester.pump(const Duration(milliseconds: 500));
      expect(controller.currentTrack?.id, 't2');
    },
  );

  testWidgets(
    'EditorialColorBackdrop does not rebuild on playbackListenable position ticks',
    (tester) async {
      const size = Size(1280, 720);
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      var backdropBuilds = 0;
      final controller = PlayerController(libraryTracks: _sampleTracks());
      await controller.playTracks(_sampleTracks(), startIndex: 0);
      addTearDown(controller.dispose);

      await tester.pumpWidget(
        _wrap(
          NowPlayingView(
            controller: controller,
            onBackdropBuildForTest: () => backdropBuilds++,
          ),
          size: size,
        ),
      );
      await tester.pumpAndSettle();
      final initialBuilds = backdropBuilds;

      await controller.seek(const Duration(seconds: 42));
      await tester.pump(const Duration(milliseconds: 50));
      await controller.seek(const Duration(seconds: 85));
      await tester.pump(const Duration(milliseconds: 50));

      expect(backdropBuilds, equals(initialBuilds));
    },
  );
}
