import 'dart:ui' show PlatformDispatcher;

import 'package:flutter/services.dart' show MethodCall, SystemChannels;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forui/forui.dart';
import 'package:material_ui/material_ui.dart'
    show MaterialApp, MaterialPageRoute, TextButton;
import 'package:talker/talker.dart' show LogLevel;

import 'package:app_ui/src/logging/app_logger.dart';
import 'package:app_ui/src/logging/error_handler.dart';
import 'package:app_ui/src/theme/studio_dark_theme.dart';

Widget _wrap(Widget child) {
  final theme = buildStudioDarkTheme(touch: true);
  return Directionality(
    textDirection: TextDirection.ltr,
    child: FTheme(data: theme, child: child),
  );
}

void main() {
  group('AppErrorHandler', () {
    test('init installs global handlers that record and do not crash', () {
      final logger = AppLogger();
      final handler = AppErrorHandler(logger: logger);
      addTearDown(handler.dispose);

      handler.init();

      final handled = PlatformDispatcher.instance.onError!(
        StateError('boom'),
        StackTrace.current,
      );

      expect(handled, isTrue);
      expect(logger.count, 1);
      expect(logger.history.first.logLevel, LogLevel.error);
    });

    test('FlutterError.onError records the error', () {
      final logger = AppLogger();
      final handler = AppErrorHandler(logger: logger);
      addTearDown(handler.dispose);

      handler.init();

      FlutterError.onError!(
        FlutterErrorDetails(
          exception: StateError('boom'),
          stack: StackTrace.current,
          library: 'test',
        ),
      );

      expect(logger.count, 1);
      expect(logger.history.first.message, contains('Uncaught Flutter error'));
      expect(logger.history.first.message, contains('test'));
    });

    test('dispose restores the previous global handlers', () {
      final logger = AppLogger();
      final handler = AppErrorHandler(logger: logger);

      final previousFlutterHandler = FlutterError.onError;
      final previousPlatformHandler = PlatformDispatcher.instance.onError;

      handler.init();
      expect(FlutterError.onError, isNot(previousFlutterHandler));

      handler.dispose();
      expect(FlutterError.onError, previousFlutterHandler);
      expect(PlatformDispatcher.instance.onError, previousPlatformHandler);
    });

    testWidgets('report shows a popup without crashing', (tester) async {
      final logger = AppLogger();
      final navigatorKey = GlobalKey<NavigatorState>();
      final handler = AppErrorHandler(
        logger: logger,
        navigatorKey: navigatorKey,
      );
      addTearDown(handler.dispose);

      await tester.pumpWidget(
        _wrap(
          MaterialApp(
            navigatorKey: navigatorKey,
            onGenerateRoute: (settings) => null,
            home: Builder(
              builder: (context) => TextButton(
                onPressed: () => handler.report(
                  context,
                  error: StateError('boom'),
                  message: 'Playback failed',
                ),
                child: const Text('trigger'),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('trigger'));
      await tester.pumpAndSettle();

      expect(find.text('Something went wrong'), findsOneWidget);
      expect(find.text('Dismiss'), findsOneWidget);
      expect(find.text('View Logs'), findsOneWidget);
      expect(logger.count, 1);
    });

    testWidgets('View Logs dismisses the popup and opens the logs route', (
      tester,
    ) async {
      final logger = AppLogger();
      final navigatorKey = GlobalKey<NavigatorState>();
      final handler = AppErrorHandler(
        logger: logger,
        navigatorKey: navigatorKey,
      );
      addTearDown(handler.dispose);

      await tester.pumpWidget(
        _wrap(
          MaterialApp(
            navigatorKey: navigatorKey,
            onGenerateRoute: (settings) {
              if (settings.name == '/logs') {
                return MaterialPageRoute<void>(
                  builder: (_) => const Text('LOGS PAGE'),
                );
              }
              return null;
            },
            home: Builder(
              builder: (context) => TextButton(
                onPressed: () =>
                    handler.report(context, error: StateError('boom')),
                child: const Text('trigger'),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('trigger'));
      await tester.pumpAndSettle();
      expect(find.text('Something went wrong'), findsOneWidget);

      await tester.tap(find.text('View Logs'));
      await tester.pumpAndSettle();

      expect(find.text('LOGS PAGE'), findsOneWidget);
      expect(find.text('Something went wrong'), findsNothing);
    });

    test(
      'runGuarded captures errors that escape the framework handlers',
      () async {
        final logger = AppLogger();
        final handler = AppErrorHandler(logger: logger);
        addTearDown(handler.dispose);

        handler.init();

        AppErrorHandler.runGuarded(() {
          Future<void>.microtask(() => throw StateError('zone boom'));
        });

        await Future<void>.delayed(Duration.zero);

        expect(logger.count, 1);
        expect(logger.history.first.message, contains('Uncaught zone error'));
      },
    );

    test('runGuarded returns the value produced by its body', () {
      expect(AppErrorHandler.runGuarded(() => 42), 42);
    });

    test('runGuarded is safe to use before a handler is installed', () {
      expect(AppErrorHandler.runGuarded(() => 'ok'), 'ok');
    });

    test('suppresses duplicate identical errors within 1 second', () {
      final logger = AppLogger();
      final handler = AppErrorHandler(logger: logger);
      addTearDown(handler.dispose);
      handler.init();

      final err = StateError('dup-boom');
      FlutterError.onError?.call(FlutterErrorDetails(exception: err));
      PlatformDispatcher.instance.onError?.call(err, StackTrace.empty);
      expect(logger.count, 1);

      final other = StateError('other-boom');
      PlatformDispatcher.instance.onError?.call(other, StackTrace.empty);
      expect(logger.count, 2);
    });

    testWidgets(
      'error popup Copy button copies redacted error and stack trace',
      (tester) async {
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
        final navigatorKey = GlobalKey<NavigatorState>();
        final handler = AppErrorHandler(
          logger: logger,
          navigatorKey: navigatorKey,
        );
        addTearDown(handler.dispose);

        await tester.pumpWidget(
          _wrap(
            MaterialApp(
              navigatorKey: navigatorKey,
              home: Builder(
                builder: (context) => TextButton(
                  onPressed: () => handler.report(
                    context,
                    error: StateError(
                      'flutter_rust_bridge has not been initialized',
                    ),
                    stackTrace: StackTrace.fromString('#0 foo (bar.dart:12)'),
                    message: 'Uncaught error',
                  ),
                  child: const Text('trigger'),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.text('trigger'));
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('error_popup_copy_btn')), findsOneWidget);
        await tester.tap(find.byKey(const Key('error_popup_copy_btn')));
        await tester.pump();

        expect(copiedText, contains('Uncaught error'));
        expect(
          copiedText,
          contains('flutter_rust_bridge has not been initialized'),
        );
        expect(copiedText, contains('#0 foo (bar.dart:12)'));
        expect(find.text('Copied'), findsOneWidget);
        await tester.pumpAndSettle(const Duration(seconds: 3));
      },
    );
  });
}
