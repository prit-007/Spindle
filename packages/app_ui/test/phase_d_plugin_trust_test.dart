import 'package:app_ui/app_ui.dart';
import 'package:core_domain/core_domain.dart';
import 'package:material_ui/material_ui.dart' show MaterialApp;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forui/forui.dart';

Widget _wrap(Widget child) => MaterialApp(
  home: FTheme(data: buildStudioDarkTheme(touch: true), child: child),
);

void main() {
  test('D1: every PluginCapability has a plain-language label', () {
    for (final cap in PluginCapability.values) {
      final label = capabilityLabel(cap);
      expect(label, isNotEmpty);
      expect(label, isNot(cap.name));
    }
    expect(capabilityLabel(PluginCapability.contentResolver), 'Plays tracks');
    expect(capabilityLabel(PluginCapability.chartProvider), 'Shows charts');
    expect(capabilityLabel(PluginCapability.lyricsProvider), 'Provides lyrics');
    expect(
      capabilityLabel(PluginCapability.contentImporter),
      'Imports library',
    );
    expect(capabilityLabel(PluginCapability.liveStreamProvider), 'Live radio');
    expect(
      capabilityLabel(PluginCapability.searchSuggestionProvider),
      'Search suggestions',
    );
    expect(
      capabilityLabel(PluginCapability.metadataProvider),
      'Provides metadata',
    );
    expect(capabilityLabel(PluginCapability.audioSource), 'Streams audio');
  });

  test(
    'D4: every FailureCategory and PluginHealthStatus maps to plain words',
    () {
      for (final cat in FailureCategory.values) {
        expect(failureCategoryLabel(cat), isNotEmpty);
        expect(failureCategoryLabel(cat), isNot(cat.name));
      }
      expect(failureCategoryLabel(FailureCategory.timeout), 'Network timeout');
      expect(failureCategoryLabel(FailureCategory.forbidden), 'Access denied');
      expect(
        failureCategoryLabel(FailureCategory.unavailable),
        'Track no longer available',
      );
      expect(pluginHealthLabel(PluginHealthStatus.connected), 'Working');
      expect(
        pluginHealthLabel(
          PluginHealthStatus.connected,
          failureCount: 2,
          lastCategory: FailureCategory.timeout,
        ),
        'Some failures (Network timeout)',
      );
      expect(
        pluginHealthLabel(
          PluginHealthStatus.error,
          lastCategory: FailureCategory.forbidden,
        ),
        'Failing (Access denied)',
      );
    },
  );

  testWidgets(
    'D1/D2/D3/D4: PluginsView shows plain capability & health labels, Automatic fallback, and enforces domain allowlist before install',
    (tester) async {
      tester.view.physicalSize = const Size(1280, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      var installedCount = 0;
      const validItem = PluginCatalogItem(
        manifest: PluginManifest(
          id: 'ext.audius',
          name: 'Audius Discovery',
          version: '1.0.0',
          capabilities: {
            PluginCapability.contentResolver,
            PluginCapability.chartProvider,
          },
          allowedDomains: {'audius.co', 'api.example.com'},
        ),
        description: 'Audius catalog',
        downloadUrl: null,
        sha256: 'abc',
      );
      const wildcardItem = PluginCatalogItem(
        manifest: PluginManifest(
          id: 'ext.wild',
          name: 'Wildcard Plugin',
          version: '1.0.0',
          capabilities: {PluginCapability.audioSource},
          allowedDomains: {'*.example.com'},
        ),
        description: 'Wildcard test',
        sha256: 'def',
      );

      final controller = PlayerController(
        pluginsProvider: () => const [
          (
            manifest: PluginManifest(
              id: 'core.subsonic',
              name: 'OpenSubsonic',
              version: '1.0.0',
              capabilities: {PluginCapability.contentResolver},
              configSchema: [],
            ),
            enabled: true,
          ),
        ],
        initialCatalogPlugins: [
          PluginCatalogItem(
            manifest: validItem.manifest,
            description: validItem.description,
            downloadUrl: Uri.parse('https://example.com/audius.mplug'),
            sha256: validItem.sha256,
          ),
          wildcardItem,
        ],
        onInstallCatalogPlugin: (item) async {
          installedCount++;
        },
      );
      addTearDown(controller.dispose);

      await tester.pumpWidget(_wrap(PluginsView(controller: controller)));
      await tester.pumpAndSettle();

      // D1/D4: Plain labels, not raw identifiers; Working instead of Connected
      expect(find.text('Plays tracks'), findsWidgets);
      expect(find.text('contentResolver'), findsNothing);
      expect(find.text('Working'), findsOneWidget);
      expect(find.text('Connected'), findsNothing);

      // D3: Automatic fallback label and help text
      expect(find.text('Automatic fallback'), findsOneWidget);
      expect(
        find.text(
          'If a source fails, try the next one in your priority order.',
        ),
        findsOneWidget,
      );

      // Switch to Discover tab
      await tester.tap(find.text('Discover'));
      await tester.pumpAndSettle();

      // D2: Valid plugin shows domain allowlist and blocks install until tapped
      await tester.tap(find.byKey(const Key('install_catalog_ext.audius')));
      await tester.pumpAndSettle();
      expect(
        find.textContaining(
          'This plugin can connect to: audius.co, api.example.com.',
        ),
        findsOneWidget,
      );
      expect(find.byKey(const Key('allowlist_repo_url')), findsOneWidget);
      expect(installedCount, 0);

      await tester.tap(find.byKey(const Key('confirm_allow_install_button')));
      await tester.pumpAndSettle();
      expect(installedCount, 1);

      // D2: Wildcard domain disables Install button
      await tester.tap(find.byKey(const Key('install_catalog_ext.wild')));
      await tester.pumpAndSettle();
      expect(
        find.text('Wildcard domains are rejected for security.'),
        findsOneWidget,
      );
      final installBtn = tester.widget<FButton>(
        find.byKey(const Key('confirm_allow_install_button')),
      );
      expect(installBtn.onPress, isNull);
    },
  );
}
