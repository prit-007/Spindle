import 'package:app_ui/app_ui.dart';
import 'package:app_ui/src/screens/search_view.dart';
import 'package:core_domain/core_domain.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forui/forui.dart';
import 'package:material_ui/material_ui.dart' show MaterialApp;

void main() {
  testWidgets(
    'SearchView online scope shows error with Retry on failure and recovers on retry',
    (tester) async {
      tester.view.physicalSize = const Size(1000, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      var attempts = 0;
      final controller = PlayerController(
        libraryTracks: const [],
        onSearchPlugins: (query) async {
          attempts += 1;
          if (attempts == 1) {
            throw Exception('Network timeout');
          }
          return [
            Track(
              id: 'yt-1',
              title: 'Resonance',
              artist: 'HOME',
              album: 'Odyssey',
              duration: const Duration(minutes: 3, seconds: 32),
              sourceId: 'ytmusic',
              format: 'opus',
            ),
          ];
        },
      );
      addTearDown(controller.dispose);

      await tester.pumpWidget(
        FTheme(
          data: buildStudioDarkTheme(touch: false),
          child: MaterialApp(home: SearchView(controller: controller)),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Online'));
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(FTextField).first, 'resonance');
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pumpAndSettle();

      expect(attempts, 1);
      final retryBtn = find.byKey(const Key('online_search_retry_btn'));
      expect(retryBtn, findsOneWidget);

      await tester.tap(retryBtn);
      await tester.pumpAndSettle();

      expect(attempts, 2);
      expect(find.text('Resonance'), findsOneWidget);
      expect(find.text('YTMUSIC'), findsOneWidget);
    },
  );
}
