import 'package:app_ui/app_ui.dart';
import 'package:core_domain/core_domain.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forui/forui.dart';

bool _tickerEnabled(WidgetTester tester, String key) {
  final finder = find.byKey(Key(key), skipOffstage: false);
  expect(finder, findsOneWidget, reason: 'expected TickerMode $key');
  return tester.widget<TickerMode>(finder).enabled;
}

void main() {
  testWidgets('tabs are built lazily on first visit', (tester) async {
    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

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
    await tester.pumpWidget(MusicPlayerApp(controller: controller));
    await tester.pumpAndSettle();

    expect(find.byType(SettingsView, skipOffstage: false), findsNothing);

    await tester.tap(find.text('Settings').last);
    await tester.pumpAndSettle();

    expect(find.byType(SettingsView, skipOffstage: false), findsOneWidget);
  });

  testWidgets('switching tabs preserves the previous tab state', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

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
    await tester.pumpWidget(MusicPlayerApp(controller: controller));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Search').last);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(FTextField), 'harbour');
    await tester.pumpAndSettle();
    expect(find.text('Low Tide'), findsOneWidget);

    await tester.tap(find.text('Settings').last);
    await tester.pumpAndSettle();
    expect(find.text('Audio engine'), findsOneWidget);

    await tester.tap(find.text('Search').last);
    await tester.pumpAndSettle();
    expect(find.text('Low Tide'), findsOneWidget);
  });

  testWidgets('only the visible tab is ticker-enabled', (tester) async {
    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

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
    await tester.pumpWidget(MusicPlayerApp(controller: controller));
    await tester.pumpAndSettle();

    expect(_tickerEnabled(tester, 'shell_tab_ticker_0'), isTrue);
    expect(_tickerEnabled(tester, 'shell_tab_ticker_3'), isFalse);

    await tester.tap(find.text('Settings').last);
    await tester.pumpAndSettle();

    expect(_tickerEnabled(tester, 'shell_tab_ticker_0'), isFalse);
    expect(_tickerEnabled(tester, 'shell_tab_ticker_3'), isTrue);
    expect(_tickerEnabled(tester, 'shell_album_ticker'), isFalse);
  });

  testWidgets('album view disables every tab ticker', (tester) async {
    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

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
    await tester.pumpWidget(MusicPlayerApp(controller: controller));
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
      find.text('Neon'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Neon'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('album_back_button')), findsOneWidget);

    expect(_tickerEnabled(tester, 'shell_tab_ticker_0'), isFalse);
    expect(_tickerEnabled(tester, 'shell_album_ticker'), isTrue);
  });
}
