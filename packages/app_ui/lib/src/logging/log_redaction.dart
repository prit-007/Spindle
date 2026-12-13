/* Credential redaction helpers shared by the logger and the Logs page.
 *
 * Log messages can carry credentials that must never be persisted in the
 * in-memory history nor written into an exported file: bearer tokens, API
 * keys, session cookies and decryption keys.
 *
 * [redactSecrets] scrubs them from free-form text. It is applied twice:
 * once when a record is ingested (so secrets never enter the history) and
 * again when an export is produced (defence in depth for records that were
 * written before a rule existed, or that reached the history through a
 * non-string payload such as an exception object).
 */

// Placeholder substituted for every redacted value.
const String _redactionPlaceholder = '[REDACTED]';
/// `Authorization: <scheme> <credential>` headers.
final RegExp _authorizationPattern = RegExp(
  r'(\bauthorization\b\s*[:=]\s*)(bearer\s+)?([^\s,;]+)',
  caseSensitive: false,
);

/// Sensitive query parameters, e.g. `?token=abc&page=2`.
final RegExp _queryParameterPattern = RegExp(
  r'\b(access_token|refresh_token|id_token|client_secret|session_secret|'
  r'decryption_key|api_key|apikey|password|passwd|token|secret)'
  r'\s*=\s*([^&\s;]+)',
  caseSensitive: false,
);

/// Sensitive key/value pairs in headers, JSON payloads and assignments.
final RegExp _keyValuePattern = RegExp(
  r'''\b(access_token|refresh_token|id_token|client_secret|session_secret|'''
  r'''decryption_key|api_key|apikey|password|passwd|token|secret|set-cookie|'''
  r'''cookie)\b(["']?)(\s*[:=]\s*)("[^"]*"|'[^']*'|[^\s,;}\]&]+)''',
  caseSensitive: false,
);

/// Bare bearer tokens that are not attached to an `Authorization` header.
final RegExp _bearerPattern = RegExp(
  r'\b(bearer)(\s+)([A-Za-z0-9._~+/=-]+)',
  caseSensitive: false,
);

/// CLI style flags, e.g. `-decryption_key 9f8e7d`.
final RegExp _decryptionKeyFlagPattern = RegExp(
  r'(-decryption[_-]?key\s+)(\S+)',
  caseSensitive: false,
);

/// Removes credentials from [value].
///
/// Ordinary messages are returned unchanged — only values attached to a
/// recognised sensitive key are masked.
String redactSecrets(String value) {
  if (value.length < 6) return value;
  if (!value.contains(':') && !value.contains('=') && !value.contains(' ')) {
    return value;
  }

  var result = value.replaceAllMapped(
    _authorizationPattern,
    (match) =>
        '${match.group(1)}${match.group(2) ?? ''}$_redactionPlaceholder',
  );

  result = result.replaceAllMapped(
    _queryParameterPattern,
    (match) => '${match.group(1)}=$_redactionPlaceholder',
  );

  result = result.replaceAllMapped(
    _keyValuePattern,
    (match) =>
        '${match.group(1)}${match.group(2)}${match.group(3)}'
        '$_redactionPlaceholder',
  );

  result = result.replaceAllMapped(
    _bearerPattern,
    (match) => '${match.group(1)}${match.group(2)}$_redactionPlaceholder',
  );

  result = result.replaceAllMapped(
    _decryptionKeyFlagPattern,
    (match) => '${match.group(1)}$_redactionPlaceholder',
  );

  return result;
}

/// Returns the first [count] frames of [stack] as a single redacted line.
///
/// The result is prefixed with `' at '` and frames are joined with `' < '` so
/// it can be appended to a one-line message. An empty string is returned when
/// there is no stack or no parsable frame.
String firstStackFrames(StackTrace? stack, {int count = 4}) {
  if (stack == null || count <= 0) return '';

  final frames = stack
      .toString()
      .split('\n')
      .map((line) => line.trim())
      .where((line) => line.startsWith('#'))
      .take(count)
      .map(redactSecrets)
      .toList(growable: false);

  if (frames.isEmpty) return '';
  return ' at ${frames.join(' < ')}';
}
