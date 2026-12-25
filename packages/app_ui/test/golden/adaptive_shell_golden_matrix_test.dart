import 'package:app_ui/app_ui.dart';
import 'package:app_ui/src/widgets/desktop_inspector.dart';
import 'package:core_domain/core_domain.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forui/forui.dart';

void main() {
  group('AdaptiveShell navigation shell by breakpoint', () {
    final tracks = List<Track>.from(PlayerController.demoLibrary);

    Future<void> pumpShell(
      WidgetTester tester, {
      required Size size,
      List<Track>? libraryTracks,
    }) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final controller = PlayerController(
        libraryTracks: libraryTracks ?? tracks,
      );
      addTearDown(controller.dispose);
      await tester.pumpWidget(MusicPlayerApp(controller: controller));
      await tester.pumpAndSettle();
    }

    testWidgets(
      '360dp compact shows bottom navigation bar, no sidebar',
      (tester) async {
        await pumpShell(tester, size: const Size(360, 800));

        expect(find.byType(FBottomNavigationBar), findsOneWidget);
        expect(find.byType(FSidebar), findsNothing);
        expect(find.byType(DesktopInspector), findsNothing);

        await expectLater(
          find.byKey(const ValueKey('shell_root')),
          matchesGoldenFile('../goldens/shell_360dp_compact.png'),
        );
      },
    );

    testWidgets(
      '700dp medium shows bottom navigation bar, no sidebar',
      (tester) async {
        await pumpShell(tester, size: const Size(700, 1200));

        expect(find.byType(FBottomNavigationBar), findsOneWidget);
        expect(find.byType(FSidebar), findsNothing);
        expect(find.byType(DesktopInspector), findsNothing);

        await expectLater(
          find.byKey(const ValueKey('shell_root')),
          matchesGoldenFile('../goldens/shell_700dp_medium.png'),
        );
      },
    );

    testWidgets(
      '1280dp expanded shows sidebar rail and inspector panel',
      (tester) async {
        await pumpShell(tester, size: const Size(1280, 800));

        expect(find.byType(FBottomNavigationBar), findsNothing);
        expect(find.byType(FSidebar), findsOneWidget);
        expect(find.byType(DesktopInspector), findsOneWidget);

        await expectLater(
          find.byKey(const ValueKey('shell_root')),
          matchesGoldenFile('../goldens/shell_1280dp_expanded.png'),
        );
      },
    );

    testWidgets(
      '1600dp large shows sidebar rail and inspector panel',
      (tester) async {
        await pumpShell(tester, size: const Size(1600, 900));

        expect(find.byType(FBottomNavigationBar), findsNothing);
        expect(find.byType(FSidebar), findsOneWidget);
        expect(find.byType(DesktopInspector), findsOneWidget);

        await expectLater(
          find.byKey(const ValueKey('shell_root')),
          matchesGoldenFile('../goldens/shell_1600dp_large.png'),
        );
      },
    );
  });
}
