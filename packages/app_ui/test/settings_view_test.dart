import 'package:core_domain/core_domain.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forui/forui.dart';
import 'package:material_ui/material_ui.dart' show MaterialApp;

import 'package:app_ui/src/player_controller.dart';
import 'package:app_ui/src/screens/settings_view.dart';
import 'package:app_ui/src/theme/studio_dark_theme.dart';
import 'package:app_ui/src/widgets/eq_panel.dart';

Widget _wrap(Widget child) {
  final theme = buildStudioDarkTheme(touch: true);
  return Directionality(
    textDirection: TextDirection.ltr,
    child: FTheme(data: theme, child: child),
  );
}

void main() {
  testWidgets('SettingsView toggles loudness normalization and EQ presets', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(800, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final controller = PlayerController();
    addTearDown(controller.dispose);

    await tester.pumpWidget(_wrap(SettingsView(controller: controller)));
    await tester.pumpAndSettle();

    expect(find.text('Audio engine'), findsOneWidget);
    expect(find.byType(FSwitch), findsAtLeastNWidgets(4));

    await tester.tap(find.byKey(const Key('loudness_switch')));
    await tester.pumpAndSettle();
    expect(controller.dspProfile.loudnessNormalization, isTrue);

    await tester.ensureVisible(find.byKey(const Key('online_artwork_switch')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('online_artwork_switch')));
    await tester.pumpAndSettle();
    expect(controller.onlineArtworkConsent, isTrue);

    await tester.scrollUntilVisible(
      find.byType(EqPanel),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    expect(find.byType(EqPanel), findsOneWidget);

    await tester.scrollUntilVisible(
      find.text('Bass Boost'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Bass Boost'));
    await tester.pumpAndSettle();
    expect(controller.selectedPreset, EqPreset.bassBoost);
    expect(controller.dspProfile.eqBands.first.gainDb, greaterThan(0));
  });

  testWidgets('SettingsView adjusts playback speed', (tester) async {
    final controller = PlayerController();
    addTearDown(controller.dispose);

    await tester.pumpWidget(_wrap(SettingsView(controller: controller)));
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('1.25x'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('1.25x'));
    await tester.pumpAndSettle();
    expect(controller.dspProfile.playbackSpeed, 1.25);
  });

  testWidgets('EQ panel reset restores flat bands after a preset', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(800, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final controller = PlayerController();
    addTearDown(controller.dispose);

    await tester.pumpWidget(_wrap(SettingsView(controller: controller)));
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
      find.byType(EqPanel),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Bass Boost'));
    await tester.pumpAndSettle();
    expect(controller.selectedPreset, EqPreset.bassBoost);
    expect(
      controller.dspProfile.eqBands.any((band) => band.gainDb != 0),
      isTrue,
    );

    await tester.tap(find.byKey(const Key('eq_reset_button')));
    await tester.pumpAndSettle();
    expect(controller.selectedPreset, EqPreset.flat);
    expect(
      controller.dspProfile.eqBands.every((band) => band.gainDb == 0),
      isTrue,
    );
  });

  testWidgets(
    'SettingsView renders Sources & Plugins and toggles plugin + Smart Replace',
    (tester) async {
      var localEnabled = true;
      var smartReplace = true;
      final controller = PlayerController(
        pluginsProvider: () => [
          (
            manifest: const PluginManifest(
              id: 'local',
              name: 'Local Library',
              version: '1.0.0',
              capabilities: {PluginCapability.contentResolver},
            ),
            enabled: localEnabled,
          ),
        ],
        onTogglePlugin: (id, enabled) {
          if (id == 'local') localEnabled = enabled;
        },
        initialSmartReplaceEnabled: smartReplace,
        onToggleSmartReplace: (enabled) => smartReplace = enabled,
      );
      addTearDown(controller.dispose);

      await tester.pumpWidget(_wrap(SettingsView(controller: controller)));
      await tester.pumpAndSettle();

      await tester.scrollUntilVisible(
        find.text('Sources & Plugins'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      expect(find.text('Sources & Plugins'), findsOneWidget);
      expect(find.text('Local Library'), findsOneWidget);

      await tester.ensureVisible(find.byKey(const Key('smart_replace_switch')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('smart_replace_switch')));
      await tester.pumpAndSettle();
      expect(smartReplace, isFalse);

      await tester.ensureVisible(find.byKey(const Key('plugin_switch_local')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('plugin_switch_local')));
      await tester.pumpAndSettle();
      expect(localEnabled, isFalse);
    },
  );

  testWidgets(
    'SettingsView exposes the About entry for Licenses & Diagnostics',
    (tester) async {
      tester.view.physicalSize = const Size(800, 2400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final controller = PlayerController();
      addTearDown(controller.dispose);

      await tester.pumpWidget(_wrap(SettingsView(controller: controller)));
      await tester.pumpAndSettle();

      await tester.scrollUntilVisible(
        find.byKey(const Key('settings_about_tile')),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('settings_about_tile')), findsOneWidget);
    },
  );

  testWidgets('SettingsView does not overflow at 400px width', (tester) async {
    tester.view.physicalSize = const Size(400, 2600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final controller = PlayerController();
    addTearDown(controller.dispose);

    await tester.pumpWidget(_wrap(SettingsView(controller: controller)));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
  });

  testWidgets('SettingsView search filters sections by keyword', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(800, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final controller = PlayerController();
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      MaterialApp(home: _wrap(SettingsView(controller: controller))),
    );
    await tester.pumpAndSettle();

    // All sections visible by default (scroll to find them).
    await tester.scrollUntilVisible(
      find.byKey(const Key('settings_about_tile')),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();

    expect(find.text('Playback & DSP'), findsOneWidget);
    expect(find.byKey(const Key('settings_about_tile')), findsOneWidget);

    await tester.scrollUntilVisible(
      find.byKey(const Key('settings_search_field')),
      -300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();

    // Type 'loudness' — should filter to sections matching.
    await tester.enterText(
      find.byKey(const Key('settings_search_field')),
      'loudness',
    );
    await tester.pumpAndSettle();

    expect(find.text('Playback & DSP'), findsOneWidget);
    expect(find.byKey(const Key('settings_about_tile')), findsNothing);

    // Clear the search.
    await tester.enterText(find.byKey(const Key('settings_search_field')), '');
    await tester.pumpAndSettle();

    expect(find.text('Playback & DSP'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.byKey(const Key('settings_about_tile')),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.byKey(const Key('settings_about_tile')), findsOneWidget);
  });

  testWidgets('SettingsView search filters individual tiles within sections', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(800, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final controller = PlayerController();
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      MaterialApp(home: _wrap(SettingsView(controller: controller))),
    );
    await tester.pumpAndSettle();

    // Type 'theme' — should show Appearance & Privacy section but only the Theme style tile.
    await tester.enterText(
      find.byKey(const Key('settings_search_field')),
      'theme',
    );
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
      find.text('Appearance & Privacy'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();

    expect(find.text('Appearance & Privacy'), findsOneWidget);
    expect(find.text('Theme style'), findsOneWidget);
    expect(find.text('Fetch missing album posters online'), findsNothing);

    // Type 'loudness' — should show Playback & DSP section but only the loudness tile.
    await tester.enterText(
      find.byKey(const Key('settings_search_field')),
      'loudness',
    );
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
      find.text('Playback & DSP'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();

    expect(find.text('Playback & DSP'), findsOneWidget);
    expect(find.text('EBU R128 loudness normalization'), findsOneWidget);
    expect(find.text('Audio engine'), findsNothing);
  });

  testWidgets('SettingsView search clears when field is emptied', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(800, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final controller = PlayerController();
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      MaterialApp(home: _wrap(SettingsView(controller: controller))),
    );
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byKey(const Key('settings_search_field')),
      'nonexistentxyz',
    );
    await tester.pumpAndSettle();

    expect(find.text('Playback & DSP'), findsNothing);

    await tester.enterText(find.byKey(const Key('settings_search_field')), '');
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
      find.byKey(const Key('settings_about_tile')),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();

    expect(find.text('Playback & DSP'), findsOneWidget);
    expect(find.byKey(const Key('settings_about_tile')), findsOneWidget);
  });
}
