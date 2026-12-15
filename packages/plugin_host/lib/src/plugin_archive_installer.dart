import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:core_domain/core_domain.dart';
import 'package:crypto/crypto.dart';
import 'package:http/http.dart' as http;

import 'plugin_repository_client.dart';

/// Result of verifying and extracting an `.mplug` archive to disk.
final class InstalledMplugBundle {
  /// Creates an installed bundle descriptor.
  const InstalledMplugBundle({
    required this.manifest,
    required this.installDir,
    required this.entrypointPath,
    required this.sha256,
    this.iconPath,
  });

  final PluginManifest manifest;
  final Directory installDir;
  final String entrypointPath;
  final String sha256;
  final String? iconPath;
}

/// Downloads, SHA-256 verifies, and extracts `.mplug` ZIP plugin bundles.
class PluginArchiveInstaller {
  /// Creates an archive installer.
  PluginArchiveInstaller({http.Client? httpClient})
    : _client = httpClient ?? http.Client();

  final http.Client _client;

  /// Computes lowercase hex SHA-256 digest for [bytes].
  static String computeSha256(List<int> bytes) =>
      sha256.convert(bytes).toString();

  /// Reconstructs a bundle for a previously extracted, persisted plugin.
  ///
  /// Used during cold-boot hydration after reading `installed_plugins` rows.
  /// Returns `null` when the install directory or entrypoint is missing.
  static InstalledMplugBundle? rehydrate({
    required PluginManifest manifest,
    required String installDirPath,
  }) {
    final installDir = Directory(installDirPath);
    if (!installDir.existsSync()) {
      return null;
    }
    const entrypoints = [
      'index.js',
      'main.js',
      'plugin.js',
      'bundle.js',
      'main.wasm',
    ];
    for (final name in entrypoints) {
      final file = File('${installDir.path}${Platform.pathSeparator}$name');
      if (file.existsSync()) {
        final icon = File(
          '${installDir.path}${Platform.pathSeparator}icon.png',
        );
        return InstalledMplugBundle(
          manifest: manifest,
          installDir: installDir,
          entrypointPath: file.path,
          sha256: '',
          iconPath: icon.existsSync() ? icon.path : null,
        );
      }
    }
    return null;
  }

  /// Downloads an `.mplug` archive from [downloadUrl], verifies [expectedSha256],
  /// and extracts it under [installRoot].
  Future<InstalledMplugBundle> installFromUrl({
    required Uri downloadUrl,
    required String expectedSha256,
    required Directory installRoot,
  }) async {
    final response = await _client.get(downloadUrl);
    if (response.statusCode >= 400) {
      throw PluginNetworkException(
        'Failed to download plugin archive (${response.statusCode})',
        statusCode: response.statusCode,
      );
    }
    return installFromBytes(
      archiveBytes: response.bodyBytes,
      expectedSha256: expectedSha256,
      installRoot: installRoot,
    );
  }

  /// Verifies and extracts raw `.mplug` ZIP [archiveBytes] under [installRoot].
  InstalledMplugBundle installFromBytes({
    required Uint8List archiveBytes,
    required Directory installRoot,
    String? expectedSha256,
  }) {
    final actualSha = computeSha256(archiveBytes);
    if (expectedSha256 != null &&
        expectedSha256.trim().isNotEmpty &&
        actualSha != expectedSha256.trim().toLowerCase()) {
      throw PluginSecurityException(
        'SHA-256 mismatch for plugin archive: expected $expectedSha256, got $actualSha',
      );
    }

    final entries = extractZipEntries(archiveBytes);
    final manifestBytes =
        entries['manifest.json'] ??
        entries['extension.json'] ??
        entries.entries
            .where(
              (e) =>
                  e.key.endsWith('/manifest.json') ||
                  e.key.endsWith('/extension.json'),
            )
            .firstOrNull
            ?.value;
    if (manifestBytes == null) {
      throw const PluginSecurityException(
        'Invalid plugin archive: missing manifest.json or extension.json',
      );
    }
    final decoded = jsonDecode(utf8.decode(manifestBytes));
    if (decoded is! Map<String, dynamic>) {
      throw const PluginSecurityException(
        'Invalid plugin archive: manifest must be a JSON object',
      );
    }
    final manifest = PluginRepositoryClient.parseManifestMap(decoded);
    if (manifest == null ||
        !PluginRepositoryClient.isManifestSecurityValid(manifest)) {
      throw const PluginSecurityException(
        'Invalid .mplug manifest or wildcard allowedDomains',
      );
    }

    const preferredEntrypoints = [
      'main.js',
      'index.js',
      'plugin.js',
      'bundle.js',
      'main.wasm',
    ];
    String? entrypointName;
    for (final candidate in preferredEntrypoints) {
      if (entries.containsKey(candidate)) {
        entrypointName = candidate;
        break;
      }
      final nested = entries.keys
          .where((k) => k.endsWith('/$candidate'))
          .firstOrNull;
      if (nested != null) {
        entrypointName = nested;
        break;
      }
    }
    if (entrypointName == null) {
      throw const PluginSecurityException(
        'Invalid plugin archive: missing JS or WASM entrypoint (main.js / index.js / main.wasm)',
      );
    }

    final pluginDir = Directory(
      '${installRoot.path}${Platform.pathSeparator}${manifest.id}',
    );
    if (!pluginDir.existsSync()) {
      pluginDir.createSync(recursive: true);
    }

    for (final entry in entries.entries) {
      final outFile = File(
        '${pluginDir.path}${Platform.pathSeparator}${entry.key}',
      );
      outFile.parent.createSync(recursive: true);
      outFile.writeAsBytesSync(entry.value, flush: true);
    }

    return InstalledMplugBundle(
      manifest: manifest,
      installDir: pluginDir,
      entrypointPath:
          '${pluginDir.path}${Platform.pathSeparator}$entrypointName',
      sha256: actualSha,
      iconPath: entries.containsKey('icon.png')
          ? '${pluginDir.path}${Platform.pathSeparator}icon.png'
          : null,
    );
  }

  /// Extracts Stored (method 0) and Deflate (method 8) entries from a ZIP byte buffer.
  static Map<String, Uint8List> extractZipEntries(Uint8List bytes) {
    final data = ByteData.sublistView(bytes);
    final result = <String, Uint8List>{};
    var offset = 0;

    while (offset + 30 <= bytes.length) {
      final sig = data.getUint32(offset, Endian.little);
      if (sig != 0x04034b50) break;

      final method = data.getUint16(offset + 8, Endian.little);
      final compressedSize = data.getUint32(offset + 18, Endian.little);
      final nameLength = data.getUint16(offset + 26, Endian.little);
      final extraLength = data.getUint16(offset + 28, Endian.little);

      final nameStart = offset + 30;
      final contentStart = nameStart + nameLength + extraLength;
      final contentEnd = contentStart + compressedSize;
      if (contentEnd > bytes.length) {
        throw const PluginSecurityException('Truncated .mplug archive');
      }

      final name = utf8.decode(
        bytes.sublist(nameStart, nameStart + nameLength),
      );
      if (name.contains('..') ||
          name.startsWith('/') ||
          name.startsWith('\\')) {
        throw PluginSecurityException('Unsafe archive entry path: $name');
      }

      if (!name.endsWith('/')) {
        final rawPayload = bytes.sublist(contentStart, contentEnd);
        if (method == 0) {
          result[name] = Uint8List.fromList(rawPayload);
        } else if (method == 8) {
          result[name] = Uint8List.fromList(
            ZLibCodec(raw: true).decode(rawPayload),
          );
        } else {
          throw PluginSecurityException(
            'Unsupported ZIP compression method $method for $name',
          );
        }
      }
      offset = contentEnd;
    }
    return result;
  }
}
