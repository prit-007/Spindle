import 'package:core_domain/core_domain.dart';
import 'package:flutter/widgets.dart';
import 'package:forui/forui.dart';

import 'package:app_ui/src/player_controller.dart';
import 'package:app_ui/src/widgets/glass_surface.dart';
import 'package:app_ui/src/widgets/track_action_sheet.dart';
import 'package:app_ui/src/widgets/track_artwork.dart';

/// Dedicated "For You" discovery screen hosting AI Picks and Auto-Suggested
/// Online recommendations with data-backed reason copy.
class ForYouView extends StatelessWidget {
  const ForYouView({
    required this.controller,
    required this.onOpenAlbum,
    super.key,
  });

  final PlayerController controller;
  final void Function(String albumTitle, List<Track> tracks, [Rect? sourceRect])
  onOpenAlbum;

  @override
  Widget build(BuildContext context) {
    final colors = context.theme.colors;
    return FScaffold(
      header: FHeader.nested(
        title: const Text('For You'),
        prefixes: [
          FHeaderAction.back(onPress: () => Navigator.of(context).pop()),
        ],
      ),
      child: ListenableBuilder(
        listenable: controller,
        builder: (context, _) {
          final aiPicks = controller.aiRecommendations;
          final suggested = controller.suggestedTracks
              .where((t) => !controller.dislikedTrackIds.contains(t.id))
              .toList(growable: false);
          final reason = controller.forYouReason();

          return Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1440),
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 100),
                children: [
                  GlassSurface(
                    key: const Key('for_you_header_card'),
                    borderRadius: BorderRadius.circular(18),
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'FOR YOU',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 1.2,
                            color: colors.primary,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          reason,
                          key: const Key('for_you_reason_line'),
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: colors.foreground,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 18),
                  if (aiPicks.isNotEmpty) ...[
                    Text(
                      'AI PICKS',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 1.2,
                        color: colors.mutedForeground,
                      ),
                    ),
                    const SizedBox(height: 8),
                    for (final track in aiPicks)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 6),
                        child: FTile(
                          prefix: TrackArtwork(
                            uri: controller.resolvedArtworkUri(track),
                            thumbnailUri: controller.resolvedThumbnailUri(
                              track,
                            ),
                            size: 42,
                            borderRadius: 10,
                            colorSeed: track.album ?? track.artist,
                          ),
                          title: Text(
                            MetadataCleaner.clean(track.title),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          subtitle: Text(
                            MetadataCleaner.clean(track.artist),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          onPress: () => controller.playTrack(track),
                          onLongPress: () => showTrackActionSheet(
                            context,
                            controller: controller,
                            track: track,
                            onOpenAlbum: onOpenAlbum,
                          ),
                        ),
                      ),
                    const SizedBox(height: 16),
                  ],
                  if (suggested.isNotEmpty) ...[
                    Text(
                      'AUTO-SUGGESTED ONLINE',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 1.2,
                        color: colors.mutedForeground,
                      ),
                    ),
                    const SizedBox(height: 8),
                    for (final track in suggested)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 6),
                        child: FTile(
                          prefix: TrackArtwork(
                            uri: controller.resolvedArtworkUri(track),
                            thumbnailUri: controller.resolvedThumbnailUri(
                              track,
                            ),
                            size: 42,
                            borderRadius: 10,
                            colorSeed: track.album ?? track.artist,
                          ),
                          title: Text(
                            MetadataCleaner.clean(track.title),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          subtitle: Text(
                            MetadataCleaner.clean(track.artist),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          onPress: () => controller.playTrack(track),
                          onLongPress: () => showTrackActionSheet(
                            context,
                            controller: controller,
                            track: track,
                            onOpenAlbum: onOpenAlbum,
                          ),
                        ),
                      ),
                  ],
                  if (aiPicks.isEmpty && suggested.isEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 24),
                      child: Text(
                        'Play a few tracks to build personalized recommendations.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 13,
                          color: colors.mutedForeground,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
