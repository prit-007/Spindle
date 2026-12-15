import 'package:core_domain/core_domain.dart';

/// Plain-language user-facing labels for [PluginCapability] values.
String capabilityLabel(PluginCapability capability) => switch (capability) {
  PluginCapability.contentResolver => 'Plays tracks',
  PluginCapability.chartProvider => 'Shows charts',
  PluginCapability.lyricsProvider => 'Provides lyrics',
  PluginCapability.contentImporter => 'Imports library',
  PluginCapability.liveStreamProvider => 'Live radio',
  PluginCapability.searchSuggestionProvider => 'Search suggestions',
  PluginCapability.metadataProvider => 'Provides metadata',
  PluginCapability.audioSource => 'Streams audio',
  PluginCapability.scrobbler => 'Scrobbles plays',
};

/// Plain-language user-facing labels for [FailureCategory] values.
String failureCategoryLabel(FailureCategory category) => switch (category) {
  FailureCategory.token => 'Sign-in required',
  FailureCategory.forbidden => 'Access denied',
  FailureCategory.expired => 'Link expired',
  FailureCategory.timeout => 'Network timeout',
  FailureCategory.rateLimit => 'Too many requests',
  FailureCategory.network => 'Network error',
  FailureCategory.decoder => 'Unsupported audio format',
  FailureCategory.unavailable => 'Track no longer available',
  FailureCategory.unknown => 'Unexpected error',
};

/// Plain-language health summary for a plugin's status and recent failures.
String pluginHealthLabel(
  PluginHealthStatus status, {
  int failureCount = 0,
  FailureCategory? lastCategory,
}) {
  final base = switch (status) {
    PluginHealthStatus.connected =>
      failureCount > 0 ? 'Some failures' : 'Working',
    PluginHealthStatus.unconfigured => 'Needs setup',
    PluginHealthStatus.error => 'Failing',
    PluginHealthStatus.disabled => 'Disabled',
  };
  if ((status == PluginHealthStatus.error || failureCount > 0) &&
      lastCategory != null) {
    return '$base (${failureCategoryLabel(lastCategory)})';
  }
  return base;
}
