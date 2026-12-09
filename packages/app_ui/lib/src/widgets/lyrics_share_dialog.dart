import 'package:core_domain/core_domain.dart';
import 'package:flutter/widgets.dart';
import 'package:forui/forui.dart';

import 'package:app_ui/src/widgets/ambient_backdrop.dart';
import 'package:app_ui/src/widgets/track_artwork.dart';

/// Editorial Lyrics-to-Card preview dialog rendered over the track's
/// [MeshBackdropPainter] gradient + cover art + signal badge.
class LyricsShareDialog extends StatelessWidget {
  const LyricsShareDialog({
    required this.track,
    required this.lines,
    required this.accentColor,
    this.artworkUri,
    super.key,
  });

  final Track track;
  final List<String> lines;
  final Color accentColor;
  final Uri? artworkUri;

  static Future<void> show(
    BuildContext context, {
    required Track track,
    required List<String> lines,
    required Color accentColor,
    Uri? artworkUri,
  }) {
    return showFDialog<void>(
      context: context,
      builder: (context, style, animation) => LyricsShareDialog(
        track: track,
        lines: lines,
        accentColor: accentColor,
        artworkUri: artworkUri,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.theme.colors;
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(24),
            child: Stack(
              children: [
                Positioned.fill(
                  child: CustomPaint(
                    painter: MeshBackdropPainter(
                      tint: accentColor,
                      baseColor: colors.background,
                      phase: 0.25,
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.all(22),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          TrackArtwork(
                            uri: artworkUri,
                            size: 46,
                            borderRadius: 10,
                            colorSeed: track.album ?? track.artist,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  track.title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                Text(
                                  track.artist,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: colors.mutedForeground,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (track.format != null)
                            FBadge(
                              variant: FBadgeVariant.secondary,
                              child: Text(track.format!.toUpperCase()),
                            ),
                        ],
                      ),
                      const SizedBox(height: 18),
                      for (final line in lines.take(4)) ...[
                        Text(
                          line,
                          style: const TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w700,
                            height: 1.35,
                          ),
                        ),
                        const SizedBox(height: 6),
                      ],
                      const SizedBox(height: 14),
                      Align(
                        alignment: Alignment.centerRight,
                        child: FButton(
                          key: const Key('close_lyrics_share_dialog'),
                          size: FButtonSizeVariant.sm,
                          mainAxisSize: MainAxisSize.min,
                          variant: FButtonVariant.outline,
                          onPress: () => Navigator.of(context).pop(),
                          child: const Text('Done'),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
