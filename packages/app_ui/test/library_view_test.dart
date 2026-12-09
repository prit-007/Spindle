import 'package:core_domain/core_domain.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forui/forui.dart';

import 'package:app_ui/src/player_controller.dart';
import 'package:app_ui/src/screens/library_view.dart';
import 'package:app_ui/src/theme/studio_dark_theme.dart';

Widget _wrap(Widget child) {
  final theme = buildStudioDarkTheme(touch: true);
  return Directionality(
    textDirection: TextDirection.ltr,
    child: FTheme(data: theme, child: child),
  );
}

void main() {
  testWidgets('LibraryView switches between Tracks, Albums grid, and Artists', (
    tester,
  ) async {
    final controller = PlayerController();
    addTearDown(controller.dispose);

    await tester.pumpWidget(_wrap(LibraryView(controller: controller)));
    await tester.pumpAndSettle();

    expect(find.text('Albums'), findsOneWidget);
    expect(find.text('Artists'), findsOneWidget);

    await tester.tap(find.text('Albums'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('albums_grid')), findsOneWidget);
    expect(find.text('Neon'), findsOneWidget);

    await tester.tap(find.text('Artists'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('artists_list')), findsOneWidget);
    expect(find.text('Aurora'), findsWidgets);
  });

  testWidgets('LibraryView shows empty state with Scan for music button', (
    tester,
  ) async {
    var scanned = false;
    final controller = PlayerController(
      libraryTracks: const <Track>[],
      onRescanLibrary: () async => scanned = true,
    );
    addTearDown(controller.dispose);

    await tester.pumpWidget(_wrap(LibraryView(controller: controller)));
    await tester.pumpAndSettle();

    expect(find.text('Scan for music'), findsOneWidget);
    await tester.tap(find.text('Scan for music'));
    await tester.pumpAndSettle();
    expect(scanned, isTrue);
  });

  testWidgets('LibraryView renders Start Radio button and Most Played shelf', (
    tester,
  ) async {
    final controller = PlayerController();
    addTearDown(controller.dispose);
    await controller.playLibraryTrack(1);
    await controller.playLibraryTrack(1);

    await tester.pumpWidget(_wrap(LibraryView(controller: controller)));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('library_radio_button')), findsOneWidget);
    expect(find.text('Most Played'), findsOneWidget);
  });

  testWidgets('LibraryView shows animated ScanProgressRing while loading', (
    tester,
  ) async {
    final controller = PlayerController(
      libraryTracks: const <Track>[],
      onRescanLibrary: () async {},
    );
    addTearDown(controller.dispose);

    controller.setLibraryLoading(true);
    await tester.pumpWidget(_wrap(LibraryView(controller: controller)));
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.byType(ScanProgressRing), findsOneWidget);
    expect(find.text('Scanning your library…'), findsOneWidget);
  });
}
