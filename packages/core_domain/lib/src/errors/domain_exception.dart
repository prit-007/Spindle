/// Base type for expected domain failures.
sealed class DomainException implements Exception {
  /// Creates a domain exception.
  const DomainException(this.message);

  /// Human-readable message.
  final String message;

  @override
  String toString() => '$runtimeType: $message';
}

/// A requested track does not exist.
final class TrackNotFoundException extends DomainException {
  /// Creates the exception.
  const TrackNotFoundException(super.message);
}

/// A plugin tried to exceed its declared capabilities or domains.
final class PluginSecurityException extends DomainException {
  /// Creates the exception.
  const PluginSecurityException(super.message);
}

/// A sandboxed plugin HTTP request failed with a network or HTTP error status.
final class PluginNetworkException extends DomainException {
  /// Creates the exception.
  const PluginNetworkException(super.message, {this.statusCode});

  /// HTTP status code when available.
  final int? statusCode;
}

/// A queue operation was invalid for the current state.
final class QueueException extends DomainException {
  /// Creates the exception.
  const QueueException(super.message);
}
