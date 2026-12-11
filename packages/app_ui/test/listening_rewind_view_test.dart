import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forui/forui.dart';
import 'package:material_ui/material_ui.dart' show MaterialApp;

import 'package:app_ui/src/player_controller.dart';
import 'package:app_ui/src/screens/listening_rewind_view.dart';
import 'package:app_ui/src/theme/studio_dark_theme.dart';

Widget _wrap(Widget child) {
  final theme = buildStudioDarkTheme(touch: true);
  return MaterialApp(
    home: Directionality(
      textDirection: TextDirection.ltr,
      child: FTheme(data: theme, child: child),
    ),
  );
}

void main() {
  testWidgets('ListeningRewindView shows empty state with no history', (
    tester,
  ) async {
    final controller = PlayerController();

    await tester.pumpWidget(
      _wrap(ListeningRewindView(controller: controller)),
    );
    await tester.pumpAndSettle();

    expect(find.text('Listening Rewind'), findsOneWidget);
    expect(find.text('No listening history yet.'), findsOneWidget);
  });

  testWidgets('ListeningRewindView shows stats after plays', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(800, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final controller = PlayerController();
    addTearDown(controller.dispose);

    // Play a couple tracks to generate history
    await controller.playLibraryTrack(0);
    await controller.playLibraryTrack(1);

    await tester.pumpWidget(
      _wrap(ListeningRewindView(controller: controller)),
    );
    await tester.pumpAndSettle();

    expect(find.text('Listening Rewind'), findsOneWidget);
    expect(find.text('No listening history yet.'), findsNothing);
    // Stats should be visible
    expect(find.text('Total Plays'), findsOneWidget);
    expect(find.text('Total Time'), findsOneWidget);
    expect(find.text('Unique Tracks'), findsOneWidget);
    expect(find.text('Unique Artists'), findsOneWidget);
  });
}
