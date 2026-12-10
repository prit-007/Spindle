import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forui/forui.dart';
import 'package:material_ui/material_ui.dart' show MaterialApp, Scaffold;

import 'package:app_ui/src/logging/app_logger.dart';
import 'package:app_ui/src/screens/logs_view.dart';
import 'package:app_ui/src/theme/studio_dark_theme.dart';

Widget _wrap(Widget child) {
  final theme = buildStudioDarkTheme(touch: true);
  return Directionality(
    textDirection: TextDirection.ltr,
    child: FTheme(
      data: theme,
      child: MaterialApp(home: Scaffold(body: child)),
    ),
  );
}

void main() {
  testWidgets('LogsView shows the empty state when nothing is logged', (
    tester,
  ) async {
    final logger = AppLogger();

    await tester.pumpWidget(_wrap(LogsView(logger: logger)));
    await tester.pumpAndSettle();

    expect(find.text('Activity Logs'), findsOneWidget);
    expect(find.text('No logs yet'), findsOneWidget);
    expect(find.byKey(const Key('logs_clear_button')), findsNothing);
    expect(find.byKey(const Key('logs_export_button')), findsNothing);
  });

  testWidgets('LogsView renders logged messages', (tester) async {
    final logger = AppLogger();
    logger.info('Playback started');
    logger.warning('Queue is empty');

    await tester.pumpWidget(_wrap(LogsView(logger: logger)));
    await tester.pumpAndSettle();

    expect(find.text('Playback started'), findsOneWidget);
    expect(find.text('Queue is empty'), findsOneWidget);
    expect(find.byKey(const Key('logs_clear_button')), findsOneWidget);
    expect(find.byKey(const Key('logs_export_button')), findsOneWidget);
  });

  testWidgets('LogsView filters records by level', (tester) async {
    final logger = AppLogger();
    logger.info('Playback started');
    logger.warning('Queue is empty');

    await tester.pumpWidget(_wrap(LogsView(logger: logger)));
    await tester.pumpAndSettle();

    expect(find.text('Playback started'), findsOneWidget);
    expect(find.text('Queue is empty'), findsOneWidget);

    await tester.tap(find.byKey(const Key('logs_filter_warning')));
    await tester.pumpAndSettle();

    expect(find.text('Queue is empty'), findsOneWidget);
    expect(find.text('Playback started'), findsNothing);
  });

  testWidgets('LogsView clear button empties the history', (tester) async {
    final logger = AppLogger();
    logger.info('Playback started');

    await tester.pumpWidget(_wrap(LogsView(logger: logger)));
    await tester.pumpAndSettle();
    expect(find.text('Playback started'), findsOneWidget);

    await tester.tap(find.byKey(const Key('logs_clear_button')));
    await tester.pumpAndSettle();

    expect(logger.count, 0);
    expect(find.text('No logs yet'), findsOneWidget);
  });

  testWidgets('LogsView shows a detail popup for records with a stack trace', (
    tester,
  ) async {
    final logger = AppLogger();
    logger.handle(
      FormatException('boom'),
      StackTrace.current,
      'while playing',
    );

    await tester.pumpWidget(_wrap(LogsView(logger: logger)));
    await tester.pumpAndSettle();

    await tester.tap(find.text('while playing'));
    await tester.pumpAndSettle();

    expect(find.text('Log detail'), findsOneWidget);
    expect(find.textContaining('Exception:'), findsOneWidget);
  });

  testWidgets('LogsView does not overflow at 400px width', (tester) async {
    tester.view.physicalSize = const Size(400, 2600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final logger = AppLogger();
    logger.info('Navigation: opened Settings');
    logger.error('Decode failed');

    await tester.pumpWidget(_wrap(LogsView(logger: logger)));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.byKey(const Key('logs_export_button')), findsOneWidget);
  });
}
