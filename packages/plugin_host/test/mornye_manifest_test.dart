import 'dart:convert';

import 'package:core_domain/core_domain.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:plugin_host/plugin_host.dart';
import 'package:test/test.dart';

/// Mirrors the real `amzn.sflx`/`manifest.json` shipped by Mornye:
/// `type` is a list, `capabilities` is a map, `permissions` is an object,
/// and `settings` is a list of field descriptors.
Map<String, dynamic> _mornyeAmazonManifest() => {
  'name': 'amazon',
  'displayName': 'Amazon Music',
  'version': '2.3.21',
  'description': 'Amazon Music metadata & download provider for Mornye.',
  'type': ['metadata_provider', 'download_provider'],
  'capabilities': {
    'homeFeed': true,
    'downloadFallbackTier': 'hi_res',
    'requiresNativeContainerConversion': true,
  },
  'permissions': {
    'network': [
      'music.amazon.com',
      'm.media-amazon.com',
      '*.cloudfront.net',
    ],
    'storage': true,
    'file': true,
  },
  'settings': [
    {
      'key': 'homeCountry',
      'label': 'Home feed country',
      'type': 'select',
      'default': 'US',
      'options': ['US', 'GB', 'JP'],
    },
    {
      'key': 'customEndpointApiKey',
      'label': 'Custom endpoint session token',
      'type': 'string',
      'secret': true,
    },
  ],
};

void main() {
  test('PluginManifest.fromJson normalizes Mornye .sflx manifest without casts', () {
    final manifest = PluginManifest.fromJson(_mornyeAmazonManifest());

    expect(manifest.id, 'amazon');
    expect(manifest.name, 'Amazon Music');
    expect(manifest.version, '2.3.21');
    expect(manifest.isExternal, isTrue);
    expect(manifest.capabilities, {
      PluginCapability.metadataProvider,
      PluginCapability.audioSource,
    });

    expect(manifest.allowedDomains, contains('music.amazon.com'));
    expect(manifest.allowedDomains, contains('cloudfront.net'));
    expect(manifest.allowedDomains, isNot(contains('*.cloudfront.net')));

    final country = manifest.configSchema.firstWhere(
      (field) => field.key == 'homeCountry',
    );
    expect(country.type, PluginFieldType.select);
    expect(country.defaultValue, 'US');
    expect(country.options, ['US', 'GB', 'JP']);

    final token = manifest.configSchema.firstWhere(
      (field) => field.key == 'customEndpointApiKey',
    );
    expect(token.type, PluginFieldType.secret);
  });

  test('PluginManifest.fromJson still parses native list-based manifests', () {
    final manifest = PluginManifest.fromJson({
      'id': 'community.jiosaavn',
      'name': 'JioSaavn Audio',
      'version': '1.0.0',
      'capabilities': ['metadataProvider', 'audioSource'],
      'allowedDomains': ['www.jiosaavn.com'],
    });

    expect(manifest.id, 'community.jiosaavn');
    expect(manifest.allowedDomains, {'www.jiosaavn.com'});
    expect(manifest.capabilities, {
      PluginCapability.metadataProvider,
      PluginCapability.audioSource,
    });
  });

  test('PluginManifest round-trips through toJson/fromJson', () {
    final original = PluginManifest.fromJson(_mornyeAmazonManifest());
    final restored = PluginManifest.fromJson(original.toJson());

    expect(restored.id, original.id);
    expect(restored.name, original.name);
    expect(restored.capabilities, original.capabilities);
    expect(restored.allowedDomains, original.allowedDomains);
    expect(restored.configSchema.length, original.configSchema.length);
  });

  test('PluginRepositoryClient parses Mornye registry.json (extensions + snake_case)', () async {
    final client = MockClient((request) async {
      return http.Response(
        jsonEncode({
          'version': 1,
          'extensions': [
            {
              'id': 'amazon',
              'name': 'amazon',
              'display_name': 'Amazon Music',
              'version': '2.3.21',
              'description': 'Amazon Music metadata and downloads.',
              'download_url':
                  'https://raw.githubusercontent.com/mornyeapp/Mornye-Extension/main/extensions/amzn.sflx',
              'sha256': '8CF44B0FBC737C25C9E342C70EB470710F9659F4C8E67E65763F27063F932C53',
              'icon_url':
                  'https://raw.githubusercontent.com/mornyeapp/Mornye-Extension/main/icons/amazon.png',
            },
          ],
        }),
        200,
      );
    });

    final repoClient = PluginRepositoryClient(httpClient: client);
    final result = await repoClient.fetchCatalog(
      Uri.parse('https://mornye.app/registry.json'),
    );

    expect(result.items, hasLength(1));
    final item = result.items.single;
    expect(item.manifest.id, 'amazon');
    expect(item.manifest.name, 'Amazon Music');
    expect(item.downloadUrl.toString(), contains('amzn.sflx'));
    expect(
      item.sha256,
      '8cf44b0fbc737c25c9e342c70eb470710f9659f4c8e67e65763f27063f932c53',
    );
  });
}
