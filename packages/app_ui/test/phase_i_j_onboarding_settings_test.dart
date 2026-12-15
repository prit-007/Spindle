import 'package:app_ui/app_ui.dart';
import 'package:core_domain/core_domain.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forui/forui.dart';

Widget _wrap(Widget child) {
  final theme = buildStudioDarkTheme(touch: false);
  return WidgetsApp(
    color: const Color(0xFF090A0D),
    onGenerateRoute: (_) => PageRouteBuilder<void>(
      pageBuilder: (context, _, _) => FTheme(data: theme, child: child),
    ),
  );
}

void main() {
  testWidgets(
    'I1: OnboardingView completes 3-step flow and supports Skip for now',
    (tester) async {
      var completed = false;
      await tester.pumpWidget(
        _wrap(
          OnboardingView(
            onComplete: () => completed = true,
            onRequestStoragePermission: () async =>
                StoragePermissionState.granted,
            onPickFolder: () async => '/Music',
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Step 1 of 3'), findsOneWidget);
      await tester.tap(find.byKey(const Key('onboarding_continue_btn')));
      await tester.pumpAndSettle();

      expect(find.text('Step 2 of 3'), findsOneWidget);
      await tester.tap(find.byKey(const Key('onboarding_skip_btn')));
      await tester.pumpAndSettle();

      expect(find.text('Step 3 of 3'), findsOneWidget);
      await tester.tap(find.byKey(const Key('onboarding_finish_btn')));
      await tester.pumpAndSettle();
      expect(completed, isTrue);
    },
  );

  testWidgets(
    'I2: OnboardingView shows reason and Open System Settings on permission denial without looping',
    (tester) async {
      var requestCount = 0;
      var openedSettings = false;
      await tester.pumpWidget(
        _wrap(
          OnboardingView(
            initialStep: 1,
            onComplete: () {},
            onRequestStoragePermission: () async {
              requestCount++;
              return StoragePermissionState.permanentlyDenied;
            },
            onOpenSystemSettings: () => openedSettings = true,
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('onboarding_pick_folder_btn')));
      await tester.pumpAndSettle();

      expect(requestCount, 1);
      expect(
        find.byKey(const Key('onboarding_permission_denied_alert')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('onboarding_open_settings_btn')),
        findsOneWidget,
      );

      await tester.tap(find.byKey(const Key('onboarding_open_settings_btn')));
      await tester.pumpAndSettle();
      expect(openedSettings, isTrue);
    },
  );

  testWidgets(
    'I3: LibraryView empty state links to folder selection and Sources',
    (tester) async {
      var pickedFolders = false;
      var openedSources = false;
      final controller = PlayerController(libraryTracks: const <Track>[]);
      addTearDown(controller.dispose);

      await tester.pumpWidget(
        _wrap(
          LibraryView(
            controller: controller,
            onPickFolders: () => pickedFolders = true,
            onOpenSources: () => openedSources = true,
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('library_empty_folders_btn')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('library_empty_sources_btn')));
      await tester.pumpAndSettle();
      expect(pickedFolders, isTrue);
      expect(openedSources, isTrue);
    },
  );

  testWidgets(
    'J1: SettingsView search "gapless" filters to Playback gapless setting',
    (tester) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final controller = PlayerController();
      addTearDown(controller.dispose);

      await tester.pumpWidget(_wrap(SettingsView(controller: controller)));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byKey(const Key('settings_search_field')),
        'gapless',
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('playback_mode_gapless')), findsOneWidget);
      expect(find.byKey(const Key('settings_about_tile')), findsNothing);
    },
  );

  testWidgets(
    'J2: PrivacyDashboardView lists active network features and Turn off all disables every one',
    (tester) async {
      var pluginEnabled = true;
      final controller = PlayerController(
        initialOnlineArtworkConsent: true,
        pluginsProvider: () => [
          (
            manifest: const PluginManifest(
              id: 'test.plugin',
              name: 'Test Streamer',
              version: '1.0.0',
              capabilities: {PluginCapability.audioSource},
              allowedDomains: {'example.com'},
            ),
            enabled: pluginEnabled,
          ),
        ],
        onTogglePlugin: (id, enabled) {
          if (id == 'test.plugin') pluginEnabled = enabled;
        },
      );
      controller.setScrobblingEnabled(true);
      addTearDown(controller.dispose);

      await tester.pumpWidget(
        _wrap(PrivacyDashboardView(controller: controller)),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('privacy_item_artwork')), findsOneWidget);
      expect(find.byKey(const Key('privacy_item_scrobbling')), findsOneWidget);
      expect(find.byKey(const Key('privacy_item_lyrics')), findsOneWidget);
      expect(
        find.byKey(const Key('privacy_item_plugin_test.plugin')),
        findsOneWidget,
      );

      await tester.tap(find.byKey(const Key('privacy_turn_off_all_btn')));
      await tester.pumpAndSettle();

      expect(controller.onlineArtworkConsent, isFalse);
      expect(controller.onlineLyricsConsent, isFalse);
      expect(controller.scrobblingEnabled, isFalse);
      expect(controller.plugins.every((p) => !p.enabled), isTrue);
      expect(
        find.byKey(const Key('privacy_all_offline_banner')),
        findsOneWidget,
      );
    },
  );
}
