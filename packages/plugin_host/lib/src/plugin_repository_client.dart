import 'dart:convert';

import 'package:core_domain/core_domain.dart';
import 'package:http/http.dart' as http;

/// Fetches and security-validates remote plugin repository catalogs (`repo.json` / `registry.json`).
final class PluginRepositoryClient {
  PluginRepositoryClient({http.Client? httpClient})
      : _client = httpClient ?? http.Client();

  final http.Client _client;

  /// Validates that [manifest] declares explicit, non-wildcard hosts.
  static bool isManifestSecurityValid(PluginManifest manifest) {
    for (final domain in manifest.allowedDomains) {
      final clean = domain.trim();
      if (clean.isEmpty || clean == '*' || clean == '*.*') {
        return false;
      }
    }
    return true;
  }

  /// Parses a plugin manifest JSON map into a [PluginManifest].
  static PluginManifest? parseManifestMap(
    Map<String, dynamic> entry, {
    String defaultAuthor = 'External',
    bool isExternal = true,
  }) {
    final name = (entry['name'] ?? entry['title'])?.toString().trim() ?? '';
    var id =
        (entry['id'] ?? entry['packageName'] ?? entry['slug'])
            ?.toString()
            .trim() ??
        '';
    if (id.isEmpty && name.isNotEmpty) {
      id = 'ext.${name.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), '_')}';
    }
    final version = entry['version']?.toString() ?? '0.1.0';
    if (id.isEmpty || name.isEmpty) return null;

    final capNames = (entry['capabilities'] as List<dynamic>?) ?? const [];
    final caps = <PluginCapability>{};
    for (final rawCap in capNames) {
      final capName = rawCap.toString().trim();
      final mapped = switch (capName.toLowerCase()) {
        'searchsuggestions' || 'suggestions' =>
          PluginCapability.searchSuggestionProvider,
        'metadata' || 'metadataprovider' || 'search' =>
          PluginCapability.metadataProvider,
        'audio' || 'audiosource' || 'stream' => PluginCapability.audioSource,
        'lyrics' || 'lyricsprovider' => PluginCapability.lyricsProvider,
        'charts' || 'chartprovider' => PluginCapability.chartProvider,
        _ => PluginCapability.values.where((v) => v.name == capName).firstOrNull,
      };
      if (mapped != null) caps.add(mapped);
    }
    if (caps.isEmpty) {
      caps.addAll(const {
        PluginCapability.metadataProvider,
        PluginCapability.audioSource,
      });
    }

    final domains =
        ((entry['allowedDomains'] ?? entry['domains']) as List<dynamic>? ??
                const [])
            .map((d) => d.toString())
            .toSet();

    final rawSchema = (entry['configSchema'] as List<dynamic>?) ?? const [];
    final configSchema = <PluginConfigField>[];
    for (final f in rawSchema.whereType<Map<String, dynamic>>()) {
      final key = f['key']?.toString() ?? '';
      final label = f['label']?.toString() ?? key;
      if (key.isEmpty) continue;
      final typeName = f['type']?.toString() ?? 'text';
      final fieldType =
          PluginFieldType.values.where((t) => t.name == typeName).firstOrNull ??
              PluginFieldType.text;
      configSchema.add(
        PluginConfigField(
          key: key,
          label: label,
          type: fieldType,
          required: f['required'] == true,
          defaultValue: f['defaultValue']?.toString(),
          hint: f['hint']?.toString(),
          options: ((f['options'] as List<dynamic>?) ?? const [])
              .map((o) => o.toString())
              .toList(growable: false),
        ),
      );
    }

    return PluginManifest(
      id: id,
      name: name,
      version: version,
      author: entry['author']?.toString() ?? defaultAuthor,
      isExternal: isExternal,
      capabilities: caps,
      allowedDomains: domains,
      configSchema: configSchema,
    );
  }

  /// Resolves GitHub repository/tree URLs into candidate raw registry & GitHub API endpoints.
  static List<Uri> candidateEndpoints(Uri repoUrl) {
    if (repoUrl.host.toLowerCase() != 'github.com') {
      return [repoUrl];
    }
    final segs = repoUrl.pathSegments.where((s) => s.isNotEmpty).toList();
    if (segs.length < 2) {
      return [repoUrl];
    }
    final owner = segs[0];
    final repo = segs[1];
    var branch = 'main';
    var subpath = '';
    if (segs.length >= 4 && (segs[2] == 'tree' || segs[2] == 'blob')) {
      branch = segs[3];
      subpath = segs.skip(4).join('/');
    } else if (segs.length > 2) {
      subpath = segs.skip(2).join('/');
    }
    final prefix = subpath.isEmpty ? '' : '$subpath/';
    return [
      Uri.parse(
        'https://raw.githubusercontent.com/$owner/$repo/$branch/${prefix}registry.json',
      ),
      Uri.parse(
        'https://raw.githubusercontent.com/$owner/$repo/$branch/registry.json',
      ),
      Uri.parse(
        'https://raw.githubusercontent.com/$owner/$repo/$branch/${prefix}repo.json',
      ),
      Uri.parse(
        'https://api.github.com/repos/$owner/$repo/contents/$subpath?ref=$branch',
      ),
    ];
  }

  Future<({PluginRepositoryEntry repo, List<PluginCatalogItem> items})>
      fetchCatalog(
    Uri repoUrl, {
    Map<String, String> installedVersions = const {},
  }) async {
    http.Response? okResponse;
    Uri resolvedUrl = repoUrl;
    for (final endpoint in candidateEndpoints(repoUrl)) {
      final response = await _client.get(
        endpoint,
        headers: const {'Accept': 'application/json'},
      );
      if (response.statusCode == 200) {
        final trimmed = response.body.trimLeft();
        if (trimmed.startsWith('{') || trimmed.startsWith('[')) {
          okResponse = response;
          resolvedUrl = endpoint;
          break;
        }
      }
    }
    if (okResponse == null) {
      throw TrackNotFoundException(
        'Repository fetch failed for $repoUrl. Expected a registry.json, repo.json, or GitHub extensions directory.',
      );
    }

    final decoded = jsonDecode(okResponse.body);
    if (decoded is List) {
      final repo = PluginRepositoryEntry(
        id: repoUrl.host,
        name: repoUrl.pathSegments.where((s) => s.isNotEmpty).take(2).join('/'),
        url: repoUrl,
        syncedAt: DateTime.now().toUtc(),
      );
      final items = _parseDirectoryOrPluginList(
        decoded,
        repo: repo,
        installedVersions: installedVersions,
      );
      return (repo: repo, items: items);
    }

    final json = decoded as Map<String, dynamic>;
    final repoName =
        json['repoName']?.toString() ??
        json['name']?.toString() ??
        resolvedUrl.host;
    final repo = PluginRepositoryEntry(
      id: json['id']?.toString() ?? repoUrl.host,
      name: repoName,
      url: repoUrl,
      syncedAt: DateTime.now().toUtc(),
    );
    final rawPlugins =
        (json['plugins'] ?? json['extensions'] ?? json['items'])
            as List<dynamic>? ??
        const [];
    final items = _parseDirectoryOrPluginList(
      rawPlugins,
      repo: repo,
      installedVersions: installedVersions,
    );
    return (repo: repo, items: items);
  }

  List<PluginCatalogItem> _parseDirectoryOrPluginList(
    List<dynamic> rawEntries, {
    required PluginRepositoryEntry repo,
    required Map<String, String> installedVersions,
  }) {
    final items = <PluginCatalogItem>[];
    for (final entry in rawEntries.whereType<Map<String, dynamic>>()) {
      final entryType = entry['type']?.toString() ?? '';
      final isGithubDirEntry = entryType == 'file' || entryType == 'dir';
      final manifest = isGithubDirEntry
          ? null
          : parseManifestMap(entry, defaultAuthor: repo.name);
      if (manifest != null) {
        if (!isManifestSecurityValid(manifest)) {
          throw TrackNotFoundException(
            'Rejected plugin "${manifest.id}": invalid or wildcard allowedDomains.',
          );
        }
        final rawDownload =
            (entry['downloadUrl'] ?? entry['download_url'] ?? entry['url'])
                ?.toString();
        items.add(
          PluginCatalogItem(
            manifest: manifest,
            description: entry['description']?.toString() ?? '',
            installedVersion: installedVersions[manifest.id],
            downloadUrl:
                rawDownload != null ? Uri.tryParse(rawDownload) : null,
            sha256: entry['sha256']?.toString().trim().toLowerCase(),
          ),
        );
        continue;
      }

      // GitHub Contents API entry (e.g. .sflx / .mplug / .zip / extension folder).
      final fileName = entry['name']?.toString() ?? '';
      if (fileName.isEmpty || fileName.startsWith('.')) continue;
      final isBundle =
          fileName.endsWith('.sflx') ||
          fileName.endsWith('.mplug') ||
          fileName.endsWith('.zip');
      if (!isBundle && entryType != 'dir') continue;
      final stem = fileName.replaceAll(RegExp(r'\.(sflx|mplug|zip)$'), '');
      final id = 'ext.${stem.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), '_')}';
      final displayName = stem
          .replaceAll(RegExp(r'[-_]+'), ' ')
          .split(' ')
          .where((w) => w.isNotEmpty)
          .map((w) => '${w[0].toUpperCase()}${w.substring(1)}')
          .join(' ');
      final rawDownload =
          (entry['download_url'] ?? entry['html_url'] ?? entry['url'])
              ?.toString();
      items.add(
        PluginCatalogItem(
          manifest: PluginManifest(
            id: id,
            name: displayName.isEmpty ? fileName : displayName,
            version: '1.0.0',
            author: repo.name,
            isExternal: true,
            capabilities: const {
              PluginCapability.metadataProvider,
              PluginCapability.audioSource,
            },
            allowedDomains: const {'raw.githubusercontent.com', 'github.com'},
          ),
          description: 'Extension from ${repo.name} ($fileName)',
          installedVersion: installedVersions[id],
          downloadUrl: rawDownload != null ? Uri.tryParse(rawDownload) : null,
        ),
      );
    }
    return items;
  }
}
