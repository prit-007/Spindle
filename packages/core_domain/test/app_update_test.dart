import 'package:core_domain/core_domain.dart';
import 'package:test/test.dart';

void main() {
  test('isNewerSemver compares major, minor, patch, and prerelease tags', () {
    expect(isNewerSemver('1.5.0', '1.6.0'), isTrue);
    expect(isNewerSemver('v1.5.0+6', 'v1.5.1'), isTrue);
    expect(isNewerSemver('1.5.0', '1.5.0'), isFalse);
    expect(isNewerSemver('1.6.0', '1.5.9'), isFalse);
    expect(isNewerSemver('1.6.0-beta.1', '1.6.0'), isTrue);
    expect(isNewerSemver('1.6.0', '1.6.0-beta.1'), isFalse);
  });

  test('AppReleaseInfo stores release metadata cleanly', () {
    final info = AppReleaseInfo(
      version: '1.6.0',
      tagName: 'v1.6.0',
      changelog: '- YTM RDAMVM Radio\n- 120fps UI',
      publishedAt: DateTime.utc(2026, 12, 30),
      assetUrl: Uri.parse(
        'https://github.com/prit-007/Spindle/releases/download/v1.6.0/spindle-arm64-v8a.apk',
      ),
      assetName: 'spindle-arm64-v8a.apk',
      assetSha256: 'abc123',
      isPrerelease: false,
    );
    expect(info.version, '1.6.0');
    expect(info.assetSha256, 'abc123');
    expect(info.isPrerelease, isFalse);
  });
}
