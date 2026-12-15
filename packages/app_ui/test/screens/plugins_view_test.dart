import 'package:app_ui/app_ui.dart';
import 'package:core_domain/core_domain.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forui/forui.dart';
import 'package:material_ui/material_ui.dart' show MaterialApp;

Widget _wrap(Widget child, {bool touch = false}) {
  final theme = buildStudioDarkTheme(touch: touch);
  return MaterialApp(
    debugShowCheckedModeBanner: false,
    builder: (context, inner) => FTheme(data: theme, child: inner!),
    home: child,
  );
}

void main() {
  testWidgets(
    'Installed tab renders built-in and external plugins with badges & switches',
    (tester) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final plugins = [
        (
          manifest: const PluginManifest(
            id: 'local',
            name: 'Local Files',
            version: '1.0.0',
            capabilities: {PluginCapability.contentResolver},
          ),
          enabled: true,
        ),
        (
          manifest: const PluginManifest(
            id: 'jellyfin',
            name: 'Jellyfin / Emby',
            version: '1.0.0',
            capabilities: {
              PluginCapability.contentResolver,
              PluginCapability.lyricsProvider,
            },
            allowedDomains: {'jf.example.com'},
            configSchema: [
              PluginConfigField(
                key: 'url',
                label: 'Server URL',
                type: PluginFieldType.url,
                required: true,
              ),
              PluginConfigField(
                key: 'apiKey',
                label: 'API Key',
                type: PluginFieldType.secret,
                required: true,
              ),
              PluginConfigField(
                key: 'directPlay',
                label: 'Direct Play Lossless',
                type: PluginFieldType.toggle,
                defaultValue: 'true',
              ),
              PluginConfigField(
                key: 'quality',
                label: 'Transcode Quality',
                type: PluginFieldType.select,
                options: ['Original', 'Opus 320k'],
                defaultValue: 'Original',
              ),
            ],
          ),
          enabled: true,
        ),
        (
          manifest: const PluginManifest(
            id: 'ext_yt',
            name: 'External Sandbox',
            version: '0.2.0',
            isExternal: true,
            capabilities: {PluginCapability.contentResolver},
            allowedDomains: {'api.ext.example'},
          ),
          enabled: false,
        ),
      ];

      Map<String, String>? savedConfig;
      final controller = PlayerController(
        pluginsProvider: () => plugins,
        onSavePluginConfig: (id, values) async {
          savedConfig = values;
        },
      );
      addTearDown(controller.dispose);

      await tester.pumpWidget(_wrap(PluginsView(controller: controller)));
      await tester.pumpAndSettle();

      expect(find.text('Local Files'), findsWidgets);
      expect(find.text('Jellyfin / Emby'), findsWidgets);
      expect(find.text('External Sandbox'), findsOneWidget);
      expect(find.text('CORE'), findsOneWidget);
      expect(find.text('SANDBOX'), findsOneWidget);
      expect(find.byKey(const Key('plugin_switch_jellyfin')), findsOneWidget);

      // Open declarative PluginConfigDrawer for Jellyfin
      await tester.tap(find.byKey(const Key('configure_plugin_jellyfin')));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('plugin_field_url')), findsOneWidget);
      expect(find.byKey(const Key('plugin_field_apiKey')), findsOneWidget);
      expect(find.byKey(const Key('plugin_field_directPlay')), findsOneWidget);
      expect(find.byKey(const Key('plugin_field_quality')), findsOneWidget);

      await tester.enterText(
        find.byKey(const Key('plugin_field_url')),
        'https://jf.example.com',
      );
      await tester.tap(find.text('Opus 320k'));
      await tester.tap(find.byKey(const Key('plugin_save_config_button')));
      await tester.pumpAndSettle();

      expect(savedConfig?['url'], 'https://jf.example.com');
      expect(savedConfig?['quality'], 'Opus 320k');
    },
  );

  testWidgets(
    'Discover tab shows security FAlert before install & Failover tab works on mobile',
    (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      PluginCatalogItem? installed;
      final controller = PlayerController(
        pluginsProvider: () => const [
          (
            manifest: PluginManifest(
              id: 'local',
              name: 'Local Files',
              version: '1.0.0',
              capabilities: {PluginCapability.contentResolver},
            ),
            enabled: true,
          ),
          (
            manifest: PluginManifest(
              id: 'opensubsonic',
              name: 'OpenSubsonic',
              version: '1.0.0',
              capabilities: {PluginCapability.contentResolver},
            ),
            enabled: true,
          ),
        ],
        initialCatalogPlugins: const [
          PluginCatalogItem(
            manifest: PluginManifest(
              id: 'bandcamp',
              name: 'Bandcamp Public',
              version: '1.0.0',
              isExternal: true,
              capabilities: {PluginCapability.contentResolver},
              allowedDomains: {'bandcamp.com'},
            ),
            description: 'Public Bandcamp streams',
          ),
        ],
        onInstallCatalogPlugin: (item) async {
          installed = item;
        },
      );
      addTearDown(controller.dispose);

      await tester.pumpWidget(
        _wrap(PluginsView(controller: controller), touch: true),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Discover'));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('install_catalog_bandcamp')));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('sandbox_allowlist_alert')), findsOneWidget);
      expect(installed, isNull);

      await tester.tap(find.byKey(const Key('confirm_allow_install_button')));
      await tester.pumpAndSettle();
      expect(installed?.manifest.id, 'bandcamp');

      await tester.tap(find.text('Failover'));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const Key('smart_replace_priority_list')),
        findsOneWidget,
      );

      controller.reorderPluginPriority(1, 0);
      expect(controller.smartReplacePriorityIds.first, 'opensubsonic');
    },
  );
}
