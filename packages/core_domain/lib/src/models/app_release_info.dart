/// Pure-Dart metadata for an app release published on GitHub Releases.
final class AppReleaseInfo {
  const AppReleaseInfo({
    required this.version,
    required this.tagName,
    required this.changelog,
    required this.publishedAt,
    this.assetUrl,
    this.assetName,
    this.assetSha256,
    this.isPrerelease = false,
  });

  final String version;
  final String tagName;
  final String changelog;
  final DateTime publishedAt;
  final Uri? assetUrl;
  final String? assetName;
  final String? assetSha256;
  final bool isPrerelease;
}

/// Returns `true` when [latest] is strictly newer than [current] under SemVer
/// (ignoring optional `v` prefix and `+build` suffix, and treating a stable
/// release as newer than a pre-release of the same `major.minor.patch`).
bool isNewerSemver(String current, String latest) {
  final cur = _parseSemver(current);
  final lat = _parseSemver(latest);
  if (cur == null || lat == null) return false;

  if (lat.major != cur.major) return lat.major > cur.major;
  if (lat.minor != cur.minor) return lat.minor > cur.minor;
  if (lat.patch != cur.patch) return lat.patch > cur.patch;

  if (cur.prerelease != null && lat.prerelease == null) return true;
  if (cur.prerelease == null && lat.prerelease != null) return false;
  if (cur.prerelease != null && lat.prerelease != null) {
    return lat.prerelease!.compareTo(cur.prerelease!) > 0;
  }
  return false;
}

({int major, int minor, int patch, String? prerelease})? _parseSemver(
  String raw,
) {
  var cleaned = raw.trim();
  if (cleaned.startsWith('v') || cleaned.startsWith('V')) {
    cleaned = cleaned.substring(1);
  }
  final plusIdx = cleaned.indexOf('+');
  if (plusIdx >= 0) {
    cleaned = cleaned.substring(0, plusIdx);
  }
  String? prerelease;
  final dashIdx = cleaned.indexOf('-');
  if (dashIdx >= 0) {
    prerelease = cleaned.substring(dashIdx + 1);
    cleaned = cleaned.substring(0, dashIdx);
  }
  final parts = cleaned.split('.');
  if (parts.length < 3) return null;
  final major = int.tryParse(parts[0]);
  final minor = int.tryParse(parts[1]);
  final patch = int.tryParse(parts[2]);
  if (major == null || minor == null || patch == null) return null;
  return (major: major, minor: minor, patch: patch, prerelease: prerelease);
}
