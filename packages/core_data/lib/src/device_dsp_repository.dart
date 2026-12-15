import 'dart:convert';

import 'package:core_domain/core_domain.dart';

import 'database.dart';

/// Persists per-output-device [DspProfile] settings in Drift SQLite.
final class DriftDeviceDspRepository {
  DriftDeviceDspRepository(this._db);

  final AppDatabase _db;

  Future<void> saveForDevice(String deviceId, DspProfile profile) async {
    final encoded = jsonEncode(<String, dynamic>{
      'loudnessNormalization': profile.loudnessNormalization,
      'limiter': profile.limiter,
      'crossfadeMs': profile.crossfade.inMilliseconds,
      'playbackSpeed': profile.playbackSpeed,
      'eqGains': [for (final b in profile.eqBands) b.gainDb],
    });
    await _db
        .into(_db.deviceDspProfiles)
        .insertOnConflictUpdate(
          DeviceDspProfilesCompanion.insert(
            deviceId: deviceId,
            profileJson: encoded,
            updatedAtMs: DateTime.now().toUtc().millisecondsSinceEpoch,
          ),
        );
  }

  Future<DspProfile?> loadForDevice(String deviceId) async {
    final row = await (_db.select(
      _db.deviceDspProfiles,
    )..where((t) => t.deviceId.equals(deviceId))).getSingleOrNull();
    if (row == null) return null;
    final map = jsonDecode(row.profileJson) as Map<String, dynamic>;
    final gains = (map['eqGains'] as List<dynamic>? ?? const [])
        .map((e) => (e as num).toDouble())
        .toList();
    final base = DspProfile.fromPreset(EqPreset.flat);
    final bands = [
      for (var i = 0; i < base.eqBands.length; i++)
        base.eqBands[i].copyWith(
          gainDb: i < gains.length ? gains[i] : base.eqBands[i].gainDb,
        ),
    ];
    return DspProfile(
      eqBands: bands,
      loudnessNormalization: map['loudnessNormalization'] as bool? ?? false,
      limiter: map['limiter'] as bool? ?? true,
      crossfade: Duration(
        milliseconds: (map['crossfadeMs'] as num?)?.toInt() ?? 0,
      ),
      playbackSpeed: (map['playbackSpeed'] as num?)?.toDouble() ?? 1.0,
    );
  }
}
