import 'lyric_video_mood.dart';

/// Immutable per-track personal listening archive metadata.
final class TrackArchiveMeta {
  const TrackArchiveMeta({
    required this.trackId,
    required this.updatedAt,
    this.personalNote,
    this.goldenLineIndex,
    this.lyricVideoMoodOverride,
  });

  final String trackId;
  final String? personalNote;
  final int? goldenLineIndex;
  final LyricVideoMood? lyricVideoMoodOverride;
  final DateTime updatedAt;

  bool get isEmpty =>
      (personalNote == null || personalNote!.trim().isEmpty) &&
      goldenLineIndex == null &&
      lyricVideoMoodOverride == null;

  TrackArchiveMeta copyWith({
    String? personalNote,
    bool clearPersonalNote = false,
    int? goldenLineIndex,
    bool clearGoldenLineIndex = false,
    LyricVideoMood? lyricVideoMoodOverride,
    bool clearLyricVideoMoodOverride = false,
    DateTime? updatedAt,
  }) {
    return TrackArchiveMeta(
      trackId: trackId,
      personalNote: clearPersonalNote
          ? null
          : (personalNote ?? this.personalNote),
      goldenLineIndex: clearGoldenLineIndex
          ? null
          : (goldenLineIndex ?? this.goldenLineIndex),
      lyricVideoMoodOverride: clearLyricVideoMoodOverride
          ? null
          : (lyricVideoMoodOverride ?? this.lyricVideoMoodOverride),
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}
