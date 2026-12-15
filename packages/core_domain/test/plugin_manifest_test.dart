import 'package:core_domain/core_domain.dart';
import 'package:test/test.dart';

void main() {
  test(
    'PluginManifest supports configSchema, capabilities, and catalog items',
    () {
      const manifest = PluginManifest(
        id: 'jellyfin',
        name: 'Jellyfin',
        version: '1.0.0',
        author: 'Studio Core',
        capabilities: {
          PluginCapability.contentResolver,
          PluginCapability.lyricsProvider,
          PluginCapability.liveStreamProvider,
          PluginCapability.scrobbler,
        },
        allowedDomains: {'media.example.org'},
        configSchema: [
          PluginConfigField(
            key: 'url',
            label: 'Server URL',
            type: PluginFieldType.url,
            required: true,
            hint: 'https://media.example.org',
          ),
          PluginConfigField(
            key: 'token',
            label: 'API Key',
            type: PluginFieldType.secret,
            required: true,
          ),
        ],
      );

      expect(manifest.configSchema.length, 2);
      expect(
        manifest.capabilities.contains(PluginCapability.liveStreamProvider),
        isTrue,
      );
      expect(
        manifest.capabilities.contains(PluginCapability.scrobbler),
        isTrue,
      );

      const catalog = PluginCatalogItem(
        manifest: manifest,
        description: 'Self-hosted Jellyfin audio',
        installedVersion: '0.9.0',
      );
      expect(catalog.isInstalled, isTrue);
      expect(catalog.hasUpdate, isTrue);

      const live = Track(
        id: 'radio-1',
        title: 'SomaFM Groove Salad',
        artist: 'SomaFM',
        isLiveStream: true,
      );
      expect(live.isLiveStream, isTrue);
    },
  );
}
