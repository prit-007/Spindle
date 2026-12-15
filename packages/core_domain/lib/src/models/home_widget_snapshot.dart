import 'package:core_domain/src/models/playback.dart';
import 'package:core_domain/src/models/track.dart';

/// Pure-Dart state snapshot pushed to the Android home-screen widget.
/// Never performs network calls.
final class HomeWidgetSnapshot {
  const HomeWidgetSnapshot({
    required this.title,
    required this.artist,
    required this.isPlaying,
    required this.hasNext,
    this.artworkUri,
  });

  factory HomeWidgetSnapshot.fromPlayback(
    PlaybackSnapshot playback, {
    Track? track,
    bool hasNext = false,
  }) {
    return HomeWidgetSnapshot(
      title: track?.title ?? 'Nothing playing',
      artist: track?.artist ?? '',
      artworkUri: track?.artworkUri,
      isPlaying: playback.status == PlaybackStatus.playing,
      hasNext: hasNext,
    );
  }

  final String title;
  final String artist;
  final Uri? artworkUri;
  final bool isPlaying;
  final bool hasNext;
}
