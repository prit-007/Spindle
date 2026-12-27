import 'package:core_domain/core_domain.dart';
import 'package:flutter/widgets.dart';
import 'package:forui/forui.dart';

import 'package:app_ui/src/player_controller.dart';
import 'package:app_ui/src/widgets/glass_surface.dart';
import 'package:app_ui/src/widgets/track_artwork.dart';

/// Podcast screen.
///
/// Shows a podcast/creator's details and its episode list, with play-all,
/// play-episode, and save toggles. Episodes are modeled as [Track]s whose
/// [Track.artist] matches the podcast creator.
class PodcastView extends StatefulWidget {
  const PodcastView({
    required this.controller,
    required this.podcastTitle,
    required this.episodes,
    this.onOpenAlbum,
    super.key,
  });

  final PlayerController controller;
  final String podcastTitle;
  final List<Track> episodes;
  final void Function(String albumTitle, List<Track> tracks)? onOpenAlbum;

  @override
  State<PodcastView> createState() => _PodcastViewState();
}

class _PodcastViewState extends State<PodcastView> {
  bool _saved = false;

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  void _refresh() {
    setState(() {
      _saved = widget.controller.likedTracks.any(
        (t) => t.artist == widget.podcastTitle,
      );
    });
  }

  Track? _currentEpisode() {
    final current = widget.controller.currentTrack;
    if (current == null) return null;
    for (final e in widget.episodes) {
      if (e.id == current.id) return e;
    }
    return null;
  }

  void _playAll() {
    widget.controller.playTracks(widget.episodes);
  }

  void _playEpisode(Track episode) {
    final index = widget.episodes.indexWhere((e) => e.id == episode.id);
    widget.controller.playTracks(widget.episodes, startIndex: index);
  }

  void _toggleSaved() {
    setState(() => _saved = !_saved);
    widget.controller.logger.info(
      'Podcast: ${_saved ? 'saved' : 'unsaved'} "${widget.podcastTitle}"',
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.controller,
      builder: (context, _) {
        final colors = context.theme.colors;
        final accent = widget.controller.activeAccentColor(colors.primary);
        final current = _currentEpisode();
        final totalDuration = widget.episodes.fold<Duration>(
          Duration.zero,
          (sum, e) => sum + e.duration,
        );
        return Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1020),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                GlassSurface(
                  key: const Key('podcast_hero_banner'),
                  borderRadius: BorderRadius.circular(22),
                  accentBorderColor: accent,
                  opacity: 0.78,
                  padding: const EdgeInsets.all(18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          TrackArtwork(
                            uri: widget.episodes.isNotEmpty
                                ? widget.controller.resolvedArtworkUri(
                                    widget.episodes.first,
                                  )
                                : null,
                            thumbnailUri: widget.episodes.isNotEmpty
                                ? widget.controller.resolvedThumbnailUri(
                                    widget.episodes.first,
                                  )
                                : null,
                            size: 96,
                            borderRadius: 16,
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  widget.podcastTitle,
                                  style: TextStyle(
                                    fontSize: 24,
                                    fontWeight: FontWeight.w800,
                                    color: colors.foreground,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  '${widget.episodes.length} episode'
                                  '${widget.episodes.length == 1 ? '' : 's'} '
                                  '• ${_formatDuration(totalDuration)}',
                                  style: TextStyle(
                                    fontSize: 13,
                                    color: colors.mutedForeground,
                                  ),
                                ),
                                const SizedBox(height: 12),
                                Wrap(
                                  spacing: 8,
                                  runSpacing: 8,
                                  children: [
                                    FButton(
                                      key: const Key('podcast_play_all_btn'),
                                      variant: FButtonVariant.primary,
                                      size: FButtonSizeVariant.md,
                                      onPress: _playAll,
                                      child: const Text('Play All'),
                                    ),
                                    FButton(
                                      key: const Key('podcast_shuffle_btn'),
                                      variant: FButtonVariant.outline,
                                      size: FButtonSizeVariant.md,
                                      onPress: () {
                                        widget.controller.playTracks(
                                          widget.episodes,
                                          startIndex: 0,
                                        );
                                        widget.controller.logger.info(
                                          'Podcast: shuffle play "${widget.podcastTitle}"',
                                        );
                                      },
                                      child: const Text('Shuffle'),
                                    ),
                                    FButton.icon(
                                      key: const Key('podcast_save_btn'),
                                      variant: _saved
                                          ? FButtonVariant.primary
                                          : FButtonVariant.outline,
                                      size: FButtonSizeVariant.sm,
                                      onPress: _toggleSaved,
                                      child: Text(
                                        _saved ? 'Saved' : 'Save Podcast',
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                  child: Row(
                    children: [
                      Text(
                        'Episodes',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.6,
                          color: colors.mutedForeground,
                        ),
                      ),
                      const Spacer(),
                    ],
                  ),
                ),
                Expanded(
                  child: ListView.separated(
                    itemCount: widget.episodes.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 6),
                    itemBuilder: (context, index) {
                      final episode = widget.episodes[index];
                      final isCurrent =
                          current != null && episode.id == current.id;
                      return RepaintBoundary(
                        child: FTile(
                          key: Key('podcast_episode_${episode.id}'),
                          selected: isCurrent,
                          prefix: TrackArtwork(
                            uri: widget.controller.resolvedArtworkUri(episode),
                            thumbnailUri: widget.controller
                                .resolvedThumbnailUri(episode),
                            size: 42,
                            borderRadius: 6,
                          ),
                          title: Text(
                            episode.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontWeight: FontWeight.w600,
                              color: isCurrent ? accent : colors.foreground,
                            ),
                          ),
                          subtitle: Text(
                            '${episode.artist} • ${_formatDuration(episode.duration)}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12,
                              color: colors.mutedForeground,
                            ),
                          ),
                          suffix: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              FButton.icon(
                                key: Key('podcast_episode_play_${episode.id}'),
                                variant: FButtonVariant.ghost,
                                size: FButtonSizeVariant.xs,
                                onPress: () => _playEpisode(episode),
                                child: Icon(
                                  isCurrent
                                      ? FLucideIcons.pause
                                      : FLucideIcons.play,
                                  size: 14,
                                ),
                              ),
                              const SizedBox(width: 6),
                              if (widget.onOpenAlbum != null)
                                FButton.icon(
                                  key: Key(
                                    'podcast_episode_album_${episode.id}',
                                  ),
                                  variant: FButtonVariant.ghost,
                                  size: FButtonSizeVariant.xs,
                                  onPress: () => widget.onOpenAlbum!(
                                    episode.album ?? 'Unknown Album',
                                    widget.episodes,
                                  ),
                                  child: const Icon(
                                    FLucideIcons.album,
                                    size: 14,
                                  ),
                                ),
                            ],
                          ),
                          onPress: () => _playEpisode(episode),
                        ),
                      );
                    },
                  ),
                ),
                const SizedBox(height: 112),
              ],
            ),
          ),
        );
      },
    );
  }

  String _formatDuration(Duration d) {
    final hours = d.inHours;
    final minutes = d.inMinutes.remainder(60);
    if (hours > 0) return '${hours}h ${minutes}m';
    return '${minutes}m';
  }
}
