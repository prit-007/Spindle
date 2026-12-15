import 'package:app_ui/app_ui.dart';
import 'package:core_domain/core_domain.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forui/forui.dart';

void main() {
  testWidgets(
    'N2: 463-track LibraryView scrolls and NowPlayingView expands cleanly within test budget',
    (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final tracks = [
        for (var i = 0; i < 463; i++)
          Track(
            id: 't_$i',
            title: 'Track $i',
            artist: 'Artist ${i % 25}',
            album: 'Album ${i % 15}',
            duration: const Duration(minutes: 3),
            uri: Uri.parse('file:///track_$i.flac'),
            format: 'FLAC',
          ),
      ];
      final controller = PlayerController(libraryTracks: tracks);
      addTearDown(controller.dispose);

      await tester.pumpWidget(
        WidgetsApp(
          color: const Color(0xFF090A0D),
          builder: (context, _) => FTheme(
            data: buildStudioDarkTheme(touch: true),
            child: LibraryView(controller: controller),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.fling(
        find.byType(CustomScrollView).first,
        const Offset(0, -1200),
        1500,
      );
      await tester.pumpAndSettle();

      await tester.pumpWidget(
        WidgetsApp(
          color: const Color(0xFF090A0D),
          builder: (context, _) => FTheme(
            data: buildStudioDarkTheme(touch: true),
            child: NowPlayingView(controller: controller),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(NowPlayingView), findsOneWidget);
    },
  );
}
