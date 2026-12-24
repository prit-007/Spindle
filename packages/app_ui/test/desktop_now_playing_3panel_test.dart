import 'package:app_ui/app_ui.dart';
import 'package:app_ui/src/widgets/picture_disc_stage.dart';
import 'package:core_domain/core_domain.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forui/forui.dart';
import 'package:material_ui/material_ui.dart' show MaterialApp;

void main() {
  testWidgets(
    'NowPlayingView renders 3-panel console (Queue | Stage | Lyrics) on desktop >= 1200dp',
    (tester) async {
      tester.view.physicalSize = const Size(1440, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final tracks = [
        Track(
          id: 't1',
          title: 'Starlight',
          artist: 'Muse',
          album: 'Black Holes',
          duration: const Duration(minutes: 4),
          uri: Uri.parse('file:///music/t1.flac'),
          format: 'FLAC',
        ),
        Track(
          id: 't2',
          title: 'Knights of Cydonia',
          artist: 'Muse',
          album: 'Black Holes',
          duration: const Duration(minutes: 6),
          uri: Uri.parse('file:///music/t2.flac'),
          format: 'FLAC',
        ),
      ];
      final controller = PlayerController(libraryTracks: tracks);
      addTearDown(controller.dispose);
      await controller.playTracks(tracks, startIndex: 0);

      await tester.pumpWidget(
        FTheme(
          data: buildStudioDarkTheme(touch: false),
          child: MaterialApp(home: NowPlayingView(controller: controller)),
        ),
      );
      await tester.pumpAndSettle();

      final queuePanel = find.byKey(
        const Key('desktop_now_playing_queue_panel'),
      );
      final sidePanel = find.byKey(const Key('desktop_now_playing_side_panel'));
      final transportBar = find.byKey(
        const Key('desktop_now_playing_transport_bar'),
      );
      final discStage = find.byType(PictureDiscStage);

      expect(queuePanel, findsOneWidget);
      expect(sidePanel, findsOneWidget);
      expect(transportBar, findsOneWidget);
      expect(discStage, findsOneWidget);

      // Verify horizontal 3-panel geometry: Queue (left) < Stage (center) < Lyrics (right).
      final queueRect = tester.getRect(queuePanel);
      final stageRect = tester.getRect(discStage);
      final sideRect = tester.getRect(sidePanel);
      expect(queueRect.right, lessThanOrEqualTo(stageRect.left + 8));
      expect(stageRect.right, lessThanOrEqualTo(sideRect.left + 8));
    },
  );
}
