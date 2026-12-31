import 'package:flutter/services.dart' show MethodCall, SystemChannels;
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

  testWidgets('LogsView shows records that are logged while it is open', (
    tester,
  ) async {
    final logger = AppLogger();

    await tester.pumpWidget(_wrap(LogsView(logger: logger)));
    await tester.pumpAndSettle();
    expect(find.text('No logs yet'), findsOneWidget);

    logger.info('Playback started');
    await tester.pumpAndSettle();

    expect(find.text('Playback started'), findsOneWidget);
    expect(find.text('No logs yet'), findsNothing);
  });

  testWidgets('LogsView clear button empties the history', (tester) async {
    final logger = AppLogger();
    logger.info('Playback started');

    await tester.pumpWidget(_wrap(LogsView(logger: logger)));
    await tester.pumpAndSettle();
    expect(find.text('Playback started'), findsOneWidget);

    await tester.tap(find.byKey(const Key('logs_clear_button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('logs_clear_confirm')));
    await tester.pumpAndSettle();

    expect(logger.count, 0);
    expect(find.text('No logs yet'), findsOneWidget);
  });

  testWidgets('LogsView shows a detail popup for records with a stack trace', (
    tester,
  ) async {
    final logger = AppLogger();
    logger.handle(FormatException('boom'), StackTrace.current, 'while playing');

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

  testWidgets('LogsView filters records by the search query', (tester) async {
    final logger = AppLogger();
    logger.info('Playback started');
    logger.info('Navigation: opened Settings');

    await tester.pumpWidget(_wrap(LogsView(logger: logger)));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byKey(const Key('logs_search_field')),
      'settings',
    );
    await tester.pumpAndSettle();

    expect(find.text('Navigation: opened Settings'), findsOneWidget);
    expect(find.text('Playback started'), findsNothing);
  });

  testWidgets('LogsView search is case-insensitive', (tester) async {
    final logger = AppLogger();
    logger.info('Navigation: opened Settings');

    await tester.pumpWidget(_wrap(LogsView(logger: logger)));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byKey(const Key('logs_search_field')),
      'SETTINGS',
    );
    await tester.pumpAndSettle();

    expect(find.text('Navigation: opened Settings'), findsOneWidget);
  });

  testWidgets('LogsView shows per-level counts in the summary', (tester) async {
    final logger = AppLogger();
    logger.info('a');
    logger.info('b');
    logger.warning('c');

    await tester.pumpWidget(_wrap(LogsView(logger: logger)));
    await tester.pumpAndSettle();

    expect(find.text('INFO 2'), findsOneWidget);
    expect(find.text('WARNING 1'), findsOneWidget);
  });

  testWidgets('LogsView clear button asks for confirmation before clearing', (
    tester,
  ) async {
    final logger = AppLogger();
    logger.info('Playback started');

    await tester.pumpWidget(_wrap(LogsView(logger: logger)));
    await tester.pumpAndSettle();
    expect(find.text('Playback started'), findsOneWidget);

    await tester.tap(find.byKey(const Key('logs_clear_button')));
    await tester.pumpAndSettle();

    expect(find.text('Clear logs?'), findsOneWidget);
    expect(logger.count, 1, reason: 'history must survive until confirmed');

    await tester.tap(find.byKey(const Key('logs_clear_confirm')));
    await tester.pumpAndSettle();

    expect(logger.count, 0);
    expect(find.text('No logs yet'), findsOneWidget);
  });

  testWidgets('LogsView clear confirmation can be dismissed without clearing', (
    tester,
  ) async {
    final logger = AppLogger();
    logger.info('Playback started');

    await tester.pumpWidget(_wrap(LogsView(logger: logger)));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('logs_clear_button')));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('logs_clear_cancel')));
    await tester.pumpAndSettle();

    expect(logger.count, 1);
    expect(find.text('Playback started'), findsOneWidget);
  });

  testWidgets('LogsView throttles rapid burst log updates', (tester) async {
    final logger = AppLogger();
    await tester.pumpWidget(_wrap(LogsView(logger: logger)));
    await tester.pumpAndSettle();

    logger.info('burst-log-0');
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.text('burst-log-0'), findsOneWidget);

    for (var i = 1; i <= 4; i++) {
      logger.info('burst-log-$i');
    }

    // Inside the 250ms cooldown window, throttled UI has not rebuilt yet.
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.text('burst-log-4'), findsNothing);

    // After the 250ms throttle window elapses, the coalesced update renders.
    await tester.pump(const Duration(milliseconds: 250));
    expect(find.text('burst-log-4'), findsOneWidget);
  });

  testWidgets('LogsView copies any log entry and detail dialog text', (
    tester,
  ) async {
    String? copiedText;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (MethodCall call) async {
        if (call.method == 'Clipboard.setData') {
          copiedText = (call.arguments as Map)['text'] as String?;
        }
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );

    final logger = AppLogger();
    logger.handle(
      StateError('bridge boom'),
      StackTrace.fromString('#0 baz (qux.dart:99)'),
      'Startup failure',
    );

    await tester.pumpWidget(_wrap(LogsView(logger: logger)));
    await tester.pumpAndSettle();

    // Quick copy directly from the tile
    expect(find.byKey(const Key('log_copy_btn')), findsOneWidget);
    await tester.tap(find.byKey(const Key('log_copy_btn')));
    await tester.pump();
    expect(copiedText, contains('Startup failure'));
    expect(copiedText, contains('bridge boom'));
    expect(copiedText, contains('#0 baz (qux.dart:99)'));

    // Copy from the detail dialog too
    copiedText = null;
    await tester.tap(find.text('Startup failure'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('log_detail_copy_btn')), findsOneWidget);
    await tester.tap(find.byKey(const Key('log_detail_copy_btn')));
    await tester.pump();
    expect(copiedText, contains('Startup failure'));
    expect(copiedText, contains('bridge boom'));
    expect(copiedText, contains('#0 baz (qux.dart:99)'));
    await tester.pumpAndSettle(const Duration(seconds: 3));
  });

  testWidgets('LogsView Copy all button copies every visible log entry', (
    tester,
  ) async {
    String? copiedText;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (MethodCall call) async {
        if (call.method == 'Clipboard.setData') {
          copiedText = (call.arguments as Map)['text'] as String?;
        }
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );

    final logger = AppLogger();
    logger.info('First event');
    logger.warning('Second event');

    await tester.pumpWidget(_wrap(LogsView(logger: logger)));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('logs_copy_all_button')), findsOneWidget);
    await tester.tap(find.byKey(const Key('logs_copy_all_button')));
    await tester.pump();

    expect(copiedText, contains('First event'));
    expect(copiedText, contains('Second event'));
    await tester.pumpAndSettle(const Duration(seconds: 3));
  });

  testWidgets('LogsView pins action bar at bottom without scrolling', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(400, 700);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final logger = AppLogger();
    for (var i = 0; i < 40; i++) {
      logger.info('Log entry #$i with enough content to fill the viewport');
    }

    await tester.pumpWidget(_wrap(LogsView(logger: logger)));
    await tester.pumpAndSettle();

    final actionBar = find.byKey(const Key('logs_action_bar'));
    expect(actionBar, findsOneWidget);
    final clearBtn = find.byKey(const Key('logs_clear_button'));
    final copyBtn = find.byKey(const Key('logs_copy_all_button'));
    final exportBtn = find.byKey(const Key('logs_export_button'));
    expect(clearBtn, findsOneWidget);
    expect(copyBtn, findsOneWidget);
    expect(exportBtn, findsOneWidget);

    // Pinned inside the viewport even before scrolling through 40 entries.
    expect(tester.getBottomRight(exportBtn).dy, lessThanOrEqualTo(700));
    expect(tester.getBottomRight(clearBtn).dy, lessThanOrEqualTo(700));
    expect(tester.getBottomRight(copyBtn).dy, lessThanOrEqualTo(700));
  });
}
