import 'package:app_ui/app_ui.dart';
import 'package:app_ui/src/widgets/picture_disc_stage.dart';
import 'package:core_domain/core_domain.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forui/forui.dart';
import 'package:material_ui/material_ui.dart' show MaterialApp;

void main() {
  testWidgets(
    'NowPlayingView renders dedicated RadioBroadcastStage instead of PictureDiscStage for live radio streams',
    (tester) async {
      tester.view.physicalSize = const Size(1280, 860);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final station = Track(
        id: 'radio-somafm-groove',
        title: 'Groove Salad',
        artist: 'SomaFM • Ambient / Downtempo',
        album: 'United States',
        duration: Duration.zero,
        uri: Uri.parse('https://ice1.somafm.com/groovesalad-128-mp3'),
        isLiveStream: true,
        sourceId: 'somafm',
        format: 'MP3',
        bitrate: 128,
      );
      final controller = PlayerController(libraryTracks: [station]);
      addTearDown(controller.dispose);
      await controller.playTracks([station], startIndex: 0);

      await tester.pumpWidget(
        FTheme(
          data: buildStudioDarkTheme(touch: false),
          child: MaterialApp(home: NowPlayingView(controller: controller)),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('radio_broadcast_stage')), findsOneWidget);
      expect(find.text('ON AIR'), findsOneWidget);
      expect(find.byType(PictureDiscStage), findsNothing);
    },
  );
}
