import 'package:core_domain/core_domain.dart';
import 'package:http/http.dart' as http;

/// An [http.BaseClient] that restricts all outbound HTTP requests to an
/// explicit domain allowlist declared in a plugin's manifest.
class AllowlistedHttpClient extends http.BaseClient {
  AllowlistedHttpClient({
    required Set<String> allowedDomains,
    http.Client? inner,
  }) : _allowedDomains = allowedDomains
           .map((d) => d.trim().toLowerCase())
           .toSet(),
       _inner = inner ?? http.Client(),
       _ownsInner = inner == null;

  final Set<String> _allowedDomains;
  final http.Client _inner;
  final bool _ownsInner;

  bool isHostAllowed(String host) {
    final normalized = host.trim().toLowerCase();
    if (normalized.isEmpty) return false;
    for (final allowed in _allowedDomains) {
      if (normalized == allowed || normalized.endsWith('.$allowed')) {
        return true;
      }
    }
    return false;
  }

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) {
    final host = request.url.host;
    if (!isHostAllowed(host)) {
      throw PluginSecurityException(
        'Domain "$host" is not in the plugin allowlist ($_allowedDomains).',
      );
    }
    return _inner.send(request);
  }

  @override
  void close() {
    if (_ownsInner) {
      _inner.close();
    }
  }
}
