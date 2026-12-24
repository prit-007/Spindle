import 'package:app_ui/app_ui.dart';
import 'package:app_ui/src/widgets/picture_disc_stage.dart';
import 'package:core_domain/core_domain.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forui/forui.dart';
import 'package:material_ui/material_ui.dart' show MaterialApp;

List<Track> _tracks(int count) => [
  for (var i = 0; i < count; i++)
    Track(
      id: 't$i',
      title: 'Session Track $i',
      artist: 'Artist ${i % 3}',
      album: 'Album ${i % 2}',
      duration: const Duration(minutes: 3, seconds: 20),
      uri: Uri.parse('file:///music/t$i.flac'),
      format: 'FLAC',
    ),
];

void main() {
  testWidgets(
    'SettingsView custom accent swatch and vinyl finish personalize controller and theme',
    (tester) async {
      tester.view.physicalSize = const Size(1280, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final controller = PlayerController(libraryTracks: _tracks(24));
      addTearDown(controller.dispose);

      await tester.pumpWidget(
        FTheme(
          data: buildStudioDarkTheme(touch: false),
          child: MaterialApp(home: SettingsView(controller: controller)),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('settings_personalize_button')));
      await tester.pumpAndSettle();

      final emeraldSwatch = find.byKey(const Key('accent_swatch_emerald'));
      await tester.tap(emeraldSwatch);
      await tester.pumpAndSettle();
      expect(controller.customAccentColor, const Color(0xFF34D399));

      final gunmetalFinish = find.byKey(const Key('vinyl_finish_gunmetal'));
      await tester.tap(gunmetalFinish);
      await tester.pumpAndSettle();
      expect(controller.vinylFinish, VinylFinish.brushedGunmetal);
    },
  );

  testWidgets(
    'HomeView renders personalized Listening Room header and signature hero stage',
    (tester) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final controller = PlayerController(
        libraryTracks: _tracks(24),
        listenerName: 'Aarav',
      );
      addTearDown(controller.dispose);

      await tester.pumpWidget(MusicPlayerApp(controller: controller));
      await tester.pumpAndSettle();

      expect(find.text("Aarav's Listening Room"), findsOneWidget);
      expect(find.byKey(const Key('home_hero_stage')), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'PictureDiscStage renders all VinylFinish styles without overflow',
    (tester) async {
      for (final finish in VinylFinish.values) {
        await tester.pumpWidget(
          Directionality(
            textDirection: TextDirection.ltr,
            child: Center(
              child: PictureDiscStage(
                artworkUri: null,
                size: 220,
                isPlaying: false,
                progress: 0.4,
                accentColor: const Color(0xFFF59E0B),
                vinylFinish: finish,
                onScrubDeltaSeconds: (_) {},
              ),
            ),
          ),
        );
        await tester.pump();
        expect(tester.takeException(), isNull);
      }
    },
  );
}
