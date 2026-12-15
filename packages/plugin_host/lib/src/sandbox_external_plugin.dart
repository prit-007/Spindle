import 'package:core_domain/core_domain.dart';

import 'plugin_archive_installer.dart';
import 'sandbox_http_bridge.dart';

/// Sandboxed [MusicProviderPlugin] backed by an extracted `.mplug` bundle and a
/// domain-allowlisted [SandboxHttpBridge].
class SandboxExternalPlugin implements MusicProviderPlugin {
  /// Creates a sandboxed external plugin from [bundle].
  SandboxExternalPlugin({
    required this.bundle,
    SandboxHttpBridge? httpBridge,
    Map<String, String> Function()? configProvider,
    this._onSearch,
    this._onResolve,
    this._onFetchLyrics,
    this._onFetchChart,
  }) : httpBridge =
           httpBridge ??
           SandboxHttpBridge(allowedDomains: bundle.manifest.allowedDomains),
       _configProvider = configProvider ?? _emptyConfig;

  static Map<String, String> _emptyConfig() => const {};

  final InstalledMplugBundle bundle;
  final SandboxHttpBridge httpBridge;
  final Map<String, String> Function() _configProvider;
  final Future<List<Track>> Function(
    SandboxHttpBridge bridge,
    Map<String, String> config,
    String query,
    int limit,
  )?
  _onSearch;
  final Future<ResolvedStream> Function(
    SandboxHttpBridge bridge,
    Map<String, String> config,
    String providerTrackId,
    AudioQuality preferred,
  )?
  _onResolve;
  final Future<LyricsPayload?> Function(
    SandboxHttpBridge bridge,
    Map<String, String> config,
    Track track,
  )?
  _onFetchLyrics;
  final Future<List<Track>> Function(
    SandboxHttpBridge bridge,
    Map<String, String> config,
    String feedId,
  )?
  _onFetchChart;

  @override
  PluginManifest get manifest => bundle.manifest;

  @override
  Future<List<Track>> searchTracks(String query, {int limit = 25}) async {
    if (_onSearch == null) return const [];
    return _onSearch(httpBridge, _configProvider(), query, limit);
  }

  @override
  Future<ResolvedStream> resolveStream(
    String providerTrackId, {
    AudioQuality preferred = AudioQuality.high,
  }) async {
    if (_onResolve == null) {
      throw TrackNotFoundException(
        'Plugin "${manifest.id}" has no active JS/WASM stream resolver bound.',
      );
    }
    return _onResolve(
      httpBridge,
      _configProvider(),
      providerTrackId,
      preferred,
    );
  }

  @override
  Future<LyricsPayload?> fetchLyrics(Track track) async {
    if (_onFetchLyrics == null) return null;
    return _onFetchLyrics(httpBridge, _configProvider(), track);
  }

  @override
  Future<List<Track>> fetchChartOrFeed(String feedId) async {
    if (_onFetchChart == null) return const [];
    return _onFetchChart(httpBridge, _configProvider(), feedId);
  }
}
