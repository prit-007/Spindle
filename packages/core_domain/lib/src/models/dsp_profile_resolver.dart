import 'package:core_domain/src/models/playback.dart';

enum DspProfileSource {
  album('Using album profile'),
  device('Using device profile'),
  global('Using global profile');

  const DspProfileSource(this.label);

  final String label;
}

/// Resolves the active [DspProfile] in priority order:
/// `albumProfile -> deviceProfile -> globalProfile`.
final class DspProfileResolver {
  static ({DspProfile profile, DspProfileSource source}) resolve({
    DspProfile? albumProfile,
    DspProfile? deviceProfile,
    required DspProfile globalProfile,
  }) {
    if (albumProfile != null) {
      return (profile: albumProfile, source: DspProfileSource.album);
    }
    if (deviceProfile != null) {
      return (profile: deviceProfile, source: DspProfileSource.device);
    }
    return (profile: globalProfile, source: DspProfileSource.global);
  }
}
