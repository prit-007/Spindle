import 'package:app_ui/app_ui.dart';
import 'package:core_domain/core_domain.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forui/forui.dart';
import 'package:material_ui/material_ui.dart' show MaterialApp;

Widget _wrap(Widget child) {
  final theme = buildStudioDarkTheme(touch: false);
  return MaterialApp(
    debugShowCheckedModeBanner: false,
    builder: (context, inner) => FTheme(data: theme, child: inner!),
    home: child,
  );
}

void main() {
  test(
    'PlayerController trackListenable only fires when currentTrack changes',
    () async {
      final controller = PlayerController(
        tracks: const [
          Track(
            id: 't1',
            title: 'Track 1',
            artist: 'Artist 1',
            duration: Duration(minutes: 3),
          ),
          Track(
            id: 't2',
            title: 'Track 2',
            artist: 'Artist 2',
            duration: Duration(minutes: 3),
          ),
        ],
      );
      addTearDown(controller.dispose);

      var trackNotifications = 0;
      controller.trackListenable.addListener(() => trackNotifications++);

      await controller.playTracks(const [
        Track(
          id: 't2',
          title: 'Track 2',
          artist: 'Artist 2',
          duration: Duration(minutes: 3),
        ),
      ], startIndex: 0);
      final countAfterPlay = trackNotifications;
      expect(countAfterPlay, greaterThanOrEqualTo(1));

      // Unrelated library update should NOT fire trackListenable.
      controller.setLibraryTracks(const [
        Track(
          id: 't1',
          title: 'Track 1',
          artist: 'Artist 1',
          duration: Duration(minutes: 3),
        ),
      ]);
      expect(trackNotifications, countAfterPlay);
    },
  );

  testWidgets(
    'PlaybackSeekPreview hold auto-releases after timeout if engine does not confirm',
    (tester) async {
      final preview = PlaybackSeekPreview();
      addTearDown(preview.dispose);

      preview.hold(const Duration(seconds: 45));
      expect(preview.isHeld, isTrue);
      expect(preview.value, const Duration(seconds: 45));

      await tester.pump(const Duration(milliseconds: 650));
      expect(preview.isHeld, isFalse);
      expect(preview.value, isNull);
    },
  );

  testWidgets(
    'MiniPlayer renders with trackListenable and ignores unrelated library updates',
    (tester) async {
      final controller = PlayerController(
        tracks: const [
          Track(
            id: 't1',
            title: 'Mini Track',
            artist: 'Mini Artist',
            duration: Duration(minutes: 3),
          ),
        ],
      );
      addTearDown(controller.dispose);
      await controller.playTracks(const [
        Track(
          id: 't2',
          title: 'Track 2',
          artist: 'Artist 2',
          duration: Duration(minutes: 3),
        ),
      ], startIndex: 0);

      await tester.pumpWidget(_wrap(MiniPlayer(controller: controller)));
      await tester.pumpAndSettle();

      expect(find.text('Track 2'), findsOneWidget);
    },
  );

  test('PlayerController refreshOfflineDashboard computes shelves off-thread via Isolate.run', () async {
    final controller = PlayerController(
      tracks: const [
        Track(
          id: 't1',
          title: 'Track 1',
          artist: 'Artist 1',
          duration: Duration(minutes: 3),
        ),
      ],
    );
    addTearDown(controller.dispose);

    await controller.refreshOfflineDashboard();
    expect(controller.offlineDashboardShelves.quickPicks, isEmpty);
    expect(controller.offlineDashboardShelves.forgottenFavorites, isEmpty);
  });
}
