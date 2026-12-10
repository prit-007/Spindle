import 'package:core_domain/core_domain.dart';
import 'package:http/http.dart' as http;

/// Domain-allowlisted HTTP bridge exposed to sandboxed JS/WASM plugins (`host.httpGet`).
class SandboxHttpBridge {
  /// Creates an HTTP bridge restricted to [allowedDomains].
  SandboxHttpBridge({
    required Iterable<String> allowedDomains,
    http.Client? client,
  })  : _allowedDomains = allowedDomains
            .map((d) => d.trim().toLowerCase())
            .where((d) => d.isNotEmpty)
            .toSet(),
        _client = client ?? http.Client();

  final Set<String> _allowedDomains;
  final http.Client _client;

  /// Declared network allowlist, lower-cased.
  Set<String> get allowedDomains => Set.unmodifiable(_allowedDomains);

  /// Fetches [rawUrl] only if its host matches [allowedDomains].
  ///
  /// Throws [PluginSecurityException] for undeclared hosts and
  /// [PluginNetworkException] for HTTP status codes >= 400.
  Future<String> get(
    String rawUrl, {
    Map<String, String> headers = const {},
  }) async {
    final uri = Uri.tryParse(rawUrl);
    if (uri == null || uri.host.isEmpty) {
      throw PluginSecurityException('Blocked request to invalid URL: $rawUrl');
    }
    final host = uri.host.toLowerCase();
    final isAllowed = _allowedDomains.any(
      (domain) => host == domain || host.endsWith('.$domain'),
    );
    if (!isAllowed) {
      throw PluginSecurityException(
        'Blocked request to undeclared host: ${uri.host}',
      );
    }
    final response = await _client.get(uri, headers: headers);
    if (response.statusCode >= 400) {
      throw PluginNetworkException(
        'HTTP ${response.statusCode} for ${uri.host}',
        statusCode: response.statusCode,
      );
    }
    return response.body;
  }
}
