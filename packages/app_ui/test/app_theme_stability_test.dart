import 'package:app_ui/app_ui.dart';
import 'package:core_domain/core_domain.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forui/forui.dart';

void main() {
  testWidgets(
    'MusicPlayerApp updates FTheme in 1 frame on accent change and ignores unrelated controller notifications',
    (tester) async {
      final controller = PlayerController(
        tracks: const [
          Track(
            id: 't1',
            sourceId: 'ytmusic',
            title: 'Online Track 1',
            artist: 'Artist 1',
            duration: Duration(minutes: 3),
          ),
          Track(
            id: 't2',
            sourceId: 'ytmusic',
            title: 'Online Track 2',
            artist: 'Artist 2',
            duration: Duration(minutes: 4),
          ),
        ],
      );
      addTearDown(controller.dispose);

      await tester.pumpWidget(MusicPlayerApp(controller: controller));
      await tester.pumpAndSettle();

      final initialTheme =
          (tester.element(find.byType(FTheme)).widget as FTheme).data;

      controller.setCustomAccentColor(const Color(0xFFE11D48));
      await tester.pump();

      final updatedTheme =
          (tester.element(find.byType(FTheme)).widget as FTheme).data;

      // Unrelated notification (e.g. library update) must keep exact same
      // FThemeData instance (no unnecessary InheritedWidget notification).
      controller.setLibraryTracks(const [
        Track(
          id: 't1',
          sourceId: 'ytmusic',
          title: 'Online Track 1',
          artist: 'Artist 1',
          duration: Duration(minutes: 3),
        ),
      ]);
      await tester.pump();
      final afterLibTheme =
          (tester.element(find.byType(FTheme)).widget as FTheme).data;

      // Unmount cleanly so AppErrorHandler restores FlutterError.onError before
      // assertions run.
      await tester.pumpWidget(const SizedBox.shrink());

      expect(updatedTheme.colors.primary, const Color(0xFFE11D48));
      expect(updatedTheme.colors.primary, isNot(initialTheme.colors.primary));
      expect(identical(afterLibTheme, updatedTheme), isTrue);
    },
  );
}
