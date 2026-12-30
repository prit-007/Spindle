import '../models/app_release_info.dart';

/// Persistence & network boundary for checking app updates without coupling
/// `app_ui` to HTTP or `dart:io`.
abstract interface class AppUpdateRepository {
  /// Fetches the latest matching release, or `null` when unavailable/disabled.
  Future<AppReleaseInfo?> fetchLatestRelease({
    bool includePrereleases = false,
    String? targetPlatform,
    String? targetArch,
  });
}
