import 'package:core_domain/core_domain.dart';

/// Mixin for source plugins that never provide lyrics.
///
/// Implements [MusicProviderPlugin.fetchLyrics] as a no-op so plugins without
/// a lyrics source do not repeat the same one-line stub. Plugins still declare
/// their own `fetchChartOrFeed` behaviour.
mixin NoLyricsPluginMixin {
  /// Lyrics are not available from this plugin.
  Future<LyricsPayload?> fetchLyrics(Track track) async => null;
}
