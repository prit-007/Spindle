import 'package:app_ui/app_ui.dart';
import 'package:core_domain/core_domain.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forui/forui.dart';
import 'package:material_ui/material_ui.dart' show MaterialApp;

void main() {
  testWidgets(
    'SettingsView hub navigates cleanly into PlaybackSettingsPage and AppearanceSettingsPage',
    (tester) async {
      tester.view.physicalSize = const Size(1000, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final controller = PlayerController();
      addTearDown(controller.dispose);

      await tester.pumpWidget(
        FTheme(
          data: buildStudioDarkTheme(touch: false),
          child: MaterialApp(
            home: SettingsView(controller: controller, useHubLayout: true),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('settings_hub_view')), findsOneWidget);
      expect(find.byKey(const Key('settings_hub_playback')), findsOneWidget);
      expect(find.byKey(const Key('settings_hub_appearance')), findsOneWidget);

      await tester.tap(find.byKey(const Key('settings_hub_playback')));
      await tester.pumpAndSettle();
      expect(find.text('10-Band Parametric Equalizer'), findsOneWidget);

      await tester.tap(find.byKey(const Key('settings_subpage_back_btn')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('settings_hub_view')), findsOneWidget);

      await tester.tap(find.byKey(const Key('settings_hub_appearance')));
      await tester.pumpAndSettle();
      expect(find.text('Moodwise track theme'), findsOneWidget);
    },
  );

  test('PlayerController activeAccentColor adapts moodwise across tracks when dynamicAccentEnabled', () async {
    final chill = Track(
      id: 'c1',
      title: 'Midnight Ambient',
      artist: 'Drift',
      genre: 'Ambient Chill',
      duration: const Duration(minutes: 3),
      uri: Uri.parse('file:///music/chill.flac'),
    );
    final rock = Track(
      id: 'r1',
      title: 'Crimson Riff',
      artist: 'Volt',
      genre: 'Rock',
      duration: const Duration(minutes: 4),
      uri: Uri.parse('file:///music/rock.flac'),
    );
    final controller = PlayerController(libraryTracks: [chill, rock]);
    addTearDown(controller.dispose);
    controller.setDynamicAccentEnabled(true);

    await controller.playTracks([chill, rock], startIndex: 0);
    final chillAccent = controller.activeAccentColor(const Color(0xFFF59E0B));

    controller.playAt(1);
    final rockAccent = controller.activeAccentColor(const Color(0xFFF59E0B));

    expect(chillAccent, const Color(0xFF38BDF8));
    expect(rockAccent, const Color(0xFFF43F5E));
    expect(chillAccent, isNot(rockAccent));
  });
}
