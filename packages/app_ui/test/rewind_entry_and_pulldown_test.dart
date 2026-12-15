import 'package:core_domain/core_domain.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forui/forui.dart';
import 'package:material_ui/material_ui.dart' show MaterialApp;

import 'package:app_ui/src/player_controller.dart';
import 'package:app_ui/src/screens/home_view.dart';
import 'package:app_ui/src/screens/library_view.dart';
import 'package:app_ui/src/screens/listening_rewind_view.dart';
import 'package:app_ui/src/theme/studio_dark_theme.dart';
import 'package:app_ui/src/widgets/listening_stats_share_dialog.dart';
import 'package:app_ui/src/widgets/reachability_pull_down.dart';
import 'package:app_ui/src/widgets/studio_skeleton.dart';

Widget _wrap(Widget child) {
  final theme = buildStudioDarkTheme(touch: false);
  return MaterialApp(
    debugShowCheckedModeBanner: false,
    builder: (context, inner) => FTheme(data: theme, child: inner!),
    home: child,
  );
}

void _phoneSurface(
  WidgetTester tester, {
  double width = 600,
  double height = 900,
}) {
  tester.view.physicalSize = Size(width, height);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

void main() {
  testWidgets(
    'tapping the HomeView Listening Rewind entry opens ListeningRewindView',
    (tester) async {
      _phoneSurface(tester, width: 420, height: 844);

      final tracks = [
        ...PlayerController.demoLibrary,
        for (var i = 0; i < 15; i++)
          Track(
            id: 'extra_$i',
            title: 'Extra $i',
            artist: 'Artist $i',
            album: 'Extra Album ${i % 3}',
            duration: const Duration(minutes: 3),
          ),
      ];
      final controller = PlayerController(libraryTracks: tracks);
      addTearDown(controller.dispose);

      await tester.pumpWidget(
        _wrap(HomeView(controller: controller, onOpenAlbum: (_, _, [_]) {})),
      );
      await tester.pumpAndSettle();

      // The entry card sits below the Listening Pulse section, so on a
      // phone-height surface the lazy ListView has not built it yet — scroll
      // until it exists, then assert and tap.
      final entry = find.byKey(const Key('home_listening_rewind_entry'));
      await tester.scrollUntilVisible(
        entry,
        200,
        scrollable: find
            .descendant(
              of: find.byType(HomeView),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      await tester.pumpAndSettle();
      expect(entry, findsOneWidget);
      await tester.tap(entry);
      await tester.pumpAndSettle();

      expect(find.byType(ListeningRewindView), findsOneWidget);
      expect(find.text('Listening Rewind'), findsOneWidget);
    },
  );

  testWidgets(
    'HomeView wraps content in ReachabilityPullDown on compact width only',
    (tester) async {
      _phoneSurface(tester, width: 600, height: 900);

      final tracks = [
        ...PlayerController.demoLibrary,
        for (var i = 0; i < 15; i++)
          Track(
            id: 'extra_$i',
            title: 'Extra $i',
            artist: 'Artist $i',
            album: 'Extra Album ${i % 3}',
            duration: const Duration(minutes: 3),
          ),
      ];
      final controller = PlayerController(libraryTracks: tracks);
      addTearDown(controller.dispose);

      final home = HomeView(
        controller: controller,
        onOpenAlbum: (_, _, [_]) {},
      );

      // Compact viewport (< 840 logical px): content is pull-down wrapped.
      await tester.pumpWidget(_wrap(home));
      await tester.pumpAndSettle();
      expect(find.byType(ReachabilityPullDown), findsOneWidget);

      // Wide viewport (>= 840 logical px): content renders unwrapped.
      tester.view.physicalSize = const Size(1000, 800);
      await tester.pumpWidget(_wrap(home));
      await tester.pumpAndSettle();
      expect(find.byType(ReachabilityPullDown), findsNothing);
    },
  );

  testWidgets(
    'LibraryView wraps content in ReachabilityPullDown on compact width only',
    (tester) async {
      _phoneSurface(tester, width: 600, height: 900);

      final tracks = [
        ...PlayerController.demoLibrary,
        for (var i = 0; i < 15; i++)
          Track(
            id: 'extra_$i',
            title: 'Extra $i',
            artist: 'Artist $i',
            album: 'Extra Album ${i % 3}',
            duration: const Duration(minutes: 3),
          ),
      ];
      final controller = PlayerController(libraryTracks: tracks);
      addTearDown(controller.dispose);

      final library = LibraryView(
        controller: controller,
        onOpenAlbum: (_, _, [_]) {},
      );

      await tester.pumpWidget(_wrap(library));
      await tester.pumpAndSettle();
      expect(find.byType(ReachabilityPullDown), findsOneWidget);

      tester.view.physicalSize = const Size(1000, 800);
      await tester.pumpWidget(_wrap(library));
      await tester.pumpAndSettle();
      expect(find.byType(ReachabilityPullDown), findsNothing);
    },
  );

  testWidgets(
    'LibraryView shows AlbumGridSkeleton during initial library loading',
    (tester) async {
      _phoneSurface(tester, width: 600, height: 900);

      // Initial scan: empty library + loading flag set (as in production
      // before any tracks have been imported).
      final controller = PlayerController(libraryTracks: const []);
      addTearDown(controller.dispose);
      controller.setLibraryLoading(true);

      await tester.pumpWidget(
        _wrap(LibraryView(controller: controller, onOpenAlbum: (_, _, [_]) {})),
      );
      // No pumpAndSettle: the scan ring and shimmer loop indefinitely.
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.byType(AlbumGridSkeleton), findsOneWidget);
      expect(find.text('Scanning your library…'), findsOneWidget);
    },
  );

  testWidgets(
    'ListeningRewindView share action opens ListeningStatsShareDialog',
    (tester) async {
      _phoneSurface(tester, width: 600, height: 900);

      final tracks = [
        ...PlayerController.demoLibrary,
        for (var i = 0; i < 15; i++)
          Track(
            id: 'extra_$i',
            title: 'Extra $i',
            artist: 'Artist $i',
            album: 'Extra Album ${i % 3}',
            duration: const Duration(minutes: 3),
          ),
      ];
      final controller = PlayerController(libraryTracks: tracks);
      addTearDown(controller.dispose);

      // Seed play history so the stats + share action are available.
      await controller.playLibraryTrack(0);
      await controller.playLibraryTrack(1);

      await tester.pumpWidget(
        _wrap(ListeningRewindView(controller: controller)),
      );
      await tester.pumpAndSettle();

      final shareButton = find.byKey(
        const Key('listening_rewind_share_button'),
      );
      expect(shareButton, findsOneWidget);

      await tester.tap(shareButton);
      await tester.pumpAndSettle();

      expect(find.byType(ListeningStatsShareDialog), findsOneWidget);
      expect(find.text('Shared from the music player'), findsOneWidget);
    },
  );
}
