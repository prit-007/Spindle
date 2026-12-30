import 'package:app_ui/app_ui.dart';
import 'package:app_ui/src/screens/settings_subpages.dart';
import 'package:core_domain/core_domain.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forui/forui.dart';

Widget _wrap(Widget child) => MediaQuery(
  data: const MediaQueryData(size: Size(420, 820)),
  child: FTheme(
    data: buildStudioDarkTheme(touch: true),
    child: Directionality(textDirection: TextDirection.ltr, child: child),
  ),
);

void main() {
  testWidgets(
    'UpdatesSettingsPage checks, displays changelog, and triggers verified install',
    (tester) async {
      var installCalled = false;
      final controller = PlayerController(
        currentAppVersion: '1.5.0',
        onCheckForUpdates: ({includePrereleases = false}) async =>
            AppReleaseInfo(
              version: '1.6.0',
              tagName: 'v1.6.0',
              changelog: '- YTM RDAMVM radio\n- 120fps UI',
              publishedAt: DateTime.utc(2026, 12, 30),
              assetUrl: Uri.parse('https://example.com/spindle.apk'),
              assetName: 'spindle-arm64-v8a.apk',
            ),
        onInstallUpdate: (release, onProgress) async {
          installCalled = true;
          onProgress(1.0);
        },
      );
      addTearDown(controller.dispose);

      await tester.pumpWidget(
        _wrap(UpdatesSettingsPage(controller: controller)),
      );
      expect(find.byKey(const Key('updates_check_button')), findsOneWidget);

      await tester.tap(find.byKey(const Key('updates_check_button')));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('updates_available_card')), findsOneWidget);
      expect(find.textContaining('v1.6.0'), findsWidgets);
      expect(find.textContaining('YTM RDAMVM radio'), findsOneWidget);

      await tester.tap(find.byKey(const Key('updates_install_button')));
      await tester.pumpAndSettle();
      expect(installCalled, isTrue);
    },
  );

  testWidgets('UpdatesSettingsPage disables self-update on F-Droid builds', (
    tester,
  ) async {
    final controller = PlayerController(
      currentAppVersion: '1.5.0',
      isFdroidBuild: true,
    );
    addTearDown(controller.dispose);

    await tester.pumpWidget(_wrap(UpdatesSettingsPage(controller: controller)));
    expect(find.byKey(const Key('updates_fdroid_notice')), findsOneWidget);
    expect(find.byKey(const Key('updates_check_button')), findsNothing);
  });
}
