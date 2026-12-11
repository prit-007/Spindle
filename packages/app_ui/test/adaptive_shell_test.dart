import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forui/forui.dart';

import 'package:app_ui/src/app.dart';
import 'package:app_ui/src/screens/settings_view.dart';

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

    await tester.pumpWidget(const MusicPlayerApp());
    await tester.pumpAndSettle();

    expect(find.byType(SettingsView, skipOffstage: false), findsNothing);

    await tester.tap(find.text('Settings').last);
    await tester.pumpAndSettle();

    expect(find.byType(SettingsView, skipOffstage: false), findsOneWidget);
  });

  testWidgets('switching tabs preserves the previous tab state', (tester) async {
    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const MusicPlayerApp());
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

    await tester.pumpWidget(const MusicPlayerApp());
    await tester.pumpAndSettle();

    expect(_tickerEnabled(tester, 'shell_tab_ticker_0'), isTrue);
    expect(_tickerEnabled(tester, 'shell_tab_ticker_5'), isFalse);

    await tester.tap(find.text('Settings').last);
    await tester.pumpAndSettle();

    expect(_tickerEnabled(tester, 'shell_tab_ticker_0'), isFalse);
    expect(_tickerEnabled(tester, 'shell_tab_ticker_5'), isTrue);
    expect(_tickerEnabled(tester, 'shell_album_ticker'), isFalse);
  });

  testWidgets('album view disables every tab ticker', (tester) async {
    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const MusicPlayerApp());
    await tester.pumpAndSettle();

    await tester.tap(find.text('Neon'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('album_back_button')), findsOneWidget);

    expect(_tickerEnabled(tester, 'shell_tab_ticker_0'), isFalse);
    expect(_tickerEnabled(tester, 'shell_album_ticker'), isTrue);
  });
}
