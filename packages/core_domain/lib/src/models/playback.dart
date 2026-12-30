/// Playback lifecycle state.
enum PlaybackStatus {
  /// Nothing loaded.
  idle,

  /// Loading or buffering.
  loading,

  /// Actively playing.
  playing,

  /// Loaded but paused.
  paused,

  /// Reached the end of the queue.
  completed,

  /// Playback failed.
  error,
}

/// Immutable snapshot of the engine's observable state.
final class PlaybackSnapshot {
  /// Creates a snapshot.
  const PlaybackSnapshot({
    this.trackId,
    this.status = PlaybackStatus.idle,
    this.position = Duration.zero,
    this.duration = Duration.zero,
    this.buffered = Duration.zero,
    this.error,
  });

  /// Idle snapshot with no track.
  const PlaybackSnapshot.idle() : this();

  /// Active track id, when known.
  final String? trackId;

  /// Current status.
  final PlaybackStatus status;

  /// Current playhead.
  final Duration position;

  /// Track duration reported by the engine.
  final Duration duration;

  /// Buffered ahead of the playhead.
  final Duration buffered;

  /// Error message when [status] is [PlaybackStatus.error].
  final String? error;

  /// Creates a copy with the given fields replaced.
  PlaybackSnapshot copyWith({
    String? trackId,
    PlaybackStatus? status,
    Duration? position,
    Duration? duration,
    Duration? buffered,
    String? error,
  }) => PlaybackSnapshot(
    trackId: trackId ?? this.trackId,
    status: status ?? this.status,
    position: position ?? this.position,
    duration: duration ?? this.duration,
    buffered: buffered ?? this.buffered,
    error: error ?? this.error,
  );

  /// Convenience flag for UI bindings.
  bool get isPlaying => status == PlaybackStatus.playing;
}

/// A queue entry handed to the audio engine.
final class AudioSourceItem {
  /// Creates a source item.
  const AudioSourceItem({
    required this.trackId,
    required this.uri,
    this.isRemote = false,
    this.headers = const {},
    this.bpm,
  });

  /// Domain track id.
  final String trackId;

  /// Local file or remote stream.
  final Uri uri;

  /// Whether the source requires network access.
  final bool isRemote;

  /// Optional HTTP request headers passed to libmpv.
  final Map<String, String> headers;

  /// Optional track tempo in beats per minute for BPM-aware crossfade.
  final double? bpm;
}

/// Preferred stream quality.
enum AudioQuality {
  /// Low bitrate.
  low,

  /// Medium bitrate.
  medium,

  /// High bitrate.
  high,

  /// Lossless.
  lossless,
}

/// One parametric EQ band.
final class EqBand {
  /// Creates an EQ band.
  const EqBand({required this.frequencyHz, required this.gainDb, this.q = 1});

  /// Center frequency in hertz.
  final double frequencyHz;

  /// Gain in decibels.
  final double gainDb;

  /// Q factor.
  final double q;

  /// Returns a copy with updated fields.
  EqBand copyWith({double? frequencyHz, double? gainDb, double? q}) => EqBand(
    frequencyHz: frequencyHz ?? this.frequencyHz,
    gainDb: gainDb ?? this.gainDb,
    q: q ?? this.q,
  );
}

/// Built-in 10-band equalizer presets.
enum EqPreset {
  /// Flat 0 dB across all bands.
  flat('Flat'),

  /// Warm low-end boost.
  bassBoost('Bass Boost'),

  /// Presence and vocal clarity boost.
  vocal('Vocal'),

  /// Subtle studio smile curve.
  studio('Studio'),

  /// Gentle low-volume night listening curve.
  lateNight('Late Night');

  const EqPreset(this.label);

  /// Human-readable preset name.
  final String label;
}

/// ReplayGain loudness normalization mode.
enum ReplayGainMode {
  /// ReplayGain disabled.
  off,

  /// Per-track normalization.
  track,

  /// Per-album normalization preserving mastering dynamics.
  album,

  /// Album gain on sequential album playback; Track gain on shuffle/radio.
  smart,
}

/// DSP settings applied to the engine.
final class DspProfile {
  /// Creates a DSP profile.
  const DspProfile({
    this.eqBands = const [],
    this.loudnessNormalization = false,
    this.limiter = true,
    this.crossfade = Duration.zero,
    this.playbackSpeed = 1,
    this.replayGainMode = ReplayGainMode.smart,
    this.bitPerfect = false,
    this.silenceTrimmer = false,
  });

  /// Builds a 10-band profile from a built-in [EqPreset].
  factory DspProfile.fromPreset(
    EqPreset preset, {
    bool loudnessNormalization = false,
    bool limiter = true,
    Duration crossfade = Duration.zero,
    double playbackSpeed = 1,
    ReplayGainMode replayGainMode = ReplayGainMode.smart,
    bool bitPerfect = false,
    bool silenceTrimmer = false,
  }) {
    final gains = switch (preset) {
      EqPreset.flat => const <double>[0, 0, 0, 0, 0, 0, 0, 0, 0, 0],
      EqPreset.bassBoost => const <double>[
        5.5,
        4.5,
        3.0,
        1.5,
        0,
        0,
        0,
        0.5,
        1.0,
        1.0,
      ],
      EqPreset.vocal => const <double>[
        -2.0,
        -1.5,
        0,
        1.5,
        3.0,
        3.5,
        2.5,
        1.0,
        0,
        -1.0,
      ],
      EqPreset.studio => const <double>[
        2.0,
        1.5,
        0.5,
        0,
        -0.5,
        0,
        1.0,
        2.0,
        2.5,
        2.0,
      ],
      EqPreset.lateNight => const <double>[
        3.0,
        2.0,
        1.0,
        0,
        -1.0,
        -1.0,
        0,
        1.5,
        2.0,
        1.0,
      ],
    };
    return DspProfile(
      eqBands: [
        for (var i = 0; i < standardFrequenciesHz.length; i++)
          EqBand(
            frequencyHz: standardFrequenciesHz[i],
            gainDb: gains[i],
            q: 1.4,
          ),
      ],
      loudnessNormalization: loudnessNormalization,
      limiter: limiter,
      crossfade: crossfade,
      playbackSpeed: playbackSpeed,
      replayGainMode: replayGainMode,
      bitPerfect: bitPerfect,
      silenceTrimmer: silenceTrimmer,
    );
  }

  /// Standard 10-band ISO center frequencies in hertz.
  static const List<double> standardFrequenciesHz = [
    31.25,
    62.5,
    125.0,
    250.0,
    500.0,
    1000.0,
    2000.0,
    4000.0,
    8000.0,
    16000.0,
  ];

  /// Parametric EQ bands.
  final List<EqBand> eqBands;

  /// EBU R128 / ReplayGain normalization.
  final bool loudnessNormalization;

  /// Anti-clipping limiter.
  final bool limiter;

  /// Crossfade duration; zero means gapless.
  final Duration crossfade;

  /// Playback rate, 1.0 is normal.
  final double playbackSpeed;

  /// Smart ReplayGain mode (album vs track vs auto).
  final ReplayGainMode replayGainMode;

  /// Exclusive bit-perfect passthrough (bypasses EQ, resampling & speed).
  final bool bitPerfect;

  /// Trim leading/trailing silence via FFmpeg `silenceremove`.
  final bool silenceTrimmer;

  /// Resolves the effective ReplayGain mode for the active queue context.
  ReplayGainMode effectiveReplayGainMode({
    required bool isShuffled,
    String? currentAlbum,
    String? adjacentAlbum,
  }) {
    if (!loudnessNormalization || replayGainMode == ReplayGainMode.off) {
      return ReplayGainMode.off;
    }
    if (replayGainMode != ReplayGainMode.smart) {
      return replayGainMode;
    }
    if (!isShuffled &&
        currentAlbum != null &&
        currentAlbum.isNotEmpty &&
        currentAlbum == adjacentAlbum) {
      return ReplayGainMode.album;
    }
    return ReplayGainMode.track;
  }

  /// Creates a copy with the given fields replaced.
  DspProfile copyWith({
    List<EqBand>? eqBands,
    bool? loudnessNormalization,
    bool? limiter,
    Duration? crossfade,
    double? playbackSpeed,
    ReplayGainMode? replayGainMode,
    bool? bitPerfect,
    bool? silenceTrimmer,
  }) => DspProfile(
    eqBands: eqBands ?? this.eqBands,
    loudnessNormalization: loudnessNormalization ?? this.loudnessNormalization,
    limiter: limiter ?? this.limiter,
    crossfade: crossfade ?? this.crossfade,
    playbackSpeed: playbackSpeed ?? this.playbackSpeed,
    replayGainMode: replayGainMode ?? this.replayGainMode,
    bitPerfect: bitPerfect ?? this.bitPerfect,
    silenceTrimmer: silenceTrimmer ?? this.silenceTrimmer,
  );

  /// Serializes this DSP profile to portable JSON.
  Map<String, dynamic> toJson() => <String, dynamic>{
    'eqBands': [
      for (final b in eqBands)
        <String, dynamic>{
          'frequencyHz': b.frequencyHz,
          'gainDb': b.gainDb,
          'q': b.q,
        },
    ],
    'loudnessNormalization': loudnessNormalization,
    'limiter': limiter,
    'crossfadeMs': crossfade.inMilliseconds,
    'playbackSpeed': playbackSpeed,
    'replayGainMode': replayGainMode.name,
    'bitPerfect': bitPerfect,
    'silenceTrimmer': silenceTrimmer,
  };

  /// Deserializes a [DspProfile] from portable JSON.
  factory DspProfile.fromJson(Map<String, dynamic> json) {
    final rawBands = json['eqBands'] as List<dynamic>? ?? const [];
    final bands = <EqBand>[
      for (final item in rawBands)
        if (item is Map)
          EqBand(
            frequencyHz: (item['frequencyHz'] as num?)?.toDouble() ?? 1000.0,
            gainDb: (item['gainDb'] as num?)?.toDouble() ?? 0.0,
            q: (item['q'] as num?)?.toDouble() ?? 1.4,
          ),
    ];
    final rgName = json['replayGainMode']?.toString();
    final rgMode = ReplayGainMode.values
        .where((m) => m.name == rgName)
        .firstOrNull;
    return DspProfile(
      eqBands: bands,
      loudnessNormalization: json['loudnessNormalization'] as bool? ?? false,
      limiter: json['limiter'] as bool? ?? true,
      crossfade: Duration(
        milliseconds: (json['crossfadeMs'] as num?)?.toInt() ?? 0,
      ),
      playbackSpeed: (json['playbackSpeed'] as num?)?.toDouble() ?? 1.0,
      replayGainMode: rgMode ?? ReplayGainMode.smart,
      bitPerfect: json['bitPerfect'] as bool? ?? false,
      silenceTrimmer: json['silenceTrimmer'] as bool? ?? false,
    );
  }
}
