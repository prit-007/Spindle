import 'package:app_ui/src/player_controller.dart';
import 'package:app_ui/src/widgets/glass_surface.dart';
import 'package:app_ui/src/widgets/lyrics_view.dart';
import 'package:app_ui/src/widgets/track_artwork.dart';
import 'package:core_domain/core_domain.dart';
import 'package:flutter/widgets.dart';
import 'package:forui/forui.dart';

/// Desktop inspector panel showing Lyrics and Up Next beside main content.
///
/// Shown at breakpoints ≥1200dp (WindowSizeClass.large / extraLarge) to the
/// right of the main tab content.
class DesktopInspector extends StatelessWidget {
  const DesktopInspector({
    required this.controller,
    super.key,
  });

  final PlayerController controller;

  @override
  Widget build(BuildContext context) {
    final colors = context.theme.colors;

    return GlassSurface(
      key: const Key('desktop_inspector'),
      borderRadius: BorderRadius.circular(0),
      opacity: 0.88,
      accentBorderColor: colors.border.withValues(alpha: 0.5),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Inspector header
          Container(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: Row(
              children: [
                Text(
                  'Inspector',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.4,
                    color: colors.mutedForeground,
                  ),
                ),
                const Spacer(),
                FButton.icon(
                  key: const Key('inspector_close_btn'),
                  size: FButtonSizeVariant.xs,
                  variant: FButtonVariant.ghost,
                  onPress: () {},
                  child: const Icon(FLucideIcons.chevronRight, size: 14),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          // Inspector tabs: Lyrics | Up Next
          _InspectorTabs(controller: controller),
          const SizedBox(height: 8),
          // Inspector content
          Expanded(
            child: _InspectorContent(controller: controller),
          ),
        ],
      ),
    );
  }
}

/// Tab selector for the inspector panel.
class _InspectorTabs extends StatelessWidget {
  const _InspectorTabs({
    required this.controller,
  });

  final PlayerController controller;

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const Key('inspector_tabs'),
      decoration: BoxDecoration(
        color: context.theme.colors.secondary.withValues(alpha: 0.3),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        children: [
          Expanded(
            child: FButton(
              key: const Key('inspector_tab_lyrics'),
              size: FButtonSizeVariant.xs,
              variant: FButtonVariant.primary,
              mainAxisSize: MainAxisSize.max,
              onPress: () {},
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(FLucideIcons.quote, size: 14),
                  const SizedBox(width: 6),
                  Text('Lyrics', style: const TextStyle(fontSize: 12)),
                ],
              ),
            ),
          ),
          Expanded(
            child: FButton(
              key: const Key('inspector_tab_queue'),
              size: FButtonSizeVariant.xs,
              variant: FButtonVariant.outline,
              mainAxisSize: MainAxisSize.max,
              onPress: () {},
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(FLucideIcons.listMusic, size: 14),
                  const SizedBox(width: 6),
                  Text('Up Next', style: const TextStyle(fontSize: 12)),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Inspector content area showing either Lyrics or Up Next.
class _InspectorContent extends StatelessWidget {
  const _InspectorContent({
    required this.controller,
  });

  final PlayerController controller;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      key: const Key('inspector_content'),
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Lyrics section
          if (controller.currentLyrics != null &&
              !controller.currentLyrics!.isEmpty) ...[
            Text(
              controller.currentTrack?.title ?? 'Lyrics',
              style: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w700,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 8),
            LyricsView(
              lyrics: controller.currentLyrics,
              position: controller.playback.position,
              offset: controller.lyricOffset,
              onNudgeOffset: controller.nudgeLyricOffset,
              onResetOffset: controller.resetLyricOffset,
              onSeekToLine: controller.seek,
              displayMode: LyricsDisplayMode.withSupplements,
              textSize: 0.85,
              isSmallScreen: true,
            ),
            const SizedBox(height: 16),
          ],
          // Up Next queue section
          Text(
            'Up Next',
            style: const TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 8),
          SizedBox(
            height: 300,
            child: _UpNextList(controller: controller),
          ),
        ],
      ),
    );
  }
}

/// Compact up-next list for the inspector panel.
class _UpNextList extends StatelessWidget {
  const _UpNextList({
    required this.controller,
  });

  final PlayerController controller;

  @override
  Widget build(BuildContext context) {
    final tracks = controller.queue.tracks;
    final currentIndex = controller.queue.currentIndex;

    if (tracks.isEmpty) {
      return Center(
        child: Text(
          'Queue is empty',
          style: TextStyle(
            fontSize: 12,
            color: context.theme.colors.mutedForeground,
          ),
        ),
      );
    }

    return ListView.builder(
      key: const Key('inspector_queue_list'),
      itemCount: tracks.length,
      itemBuilder: (context, index) {
        final track = tracks[index];
        final isCurrent = index == currentIndex;
        final colors = context.theme.colors;

        return FTile(
          key: Key('inspector_queue_$index'),
          prefix: TrackArtwork(
            uri: controller.resolvedArtworkUri(track),
                      thumbnailUri: controller.resolvedThumbnailUri(track),
            size: 32,
            borderRadius: 6,
            active: isCurrent,
            colorSeed: track.album ?? track.artist,
          ),
          title: Text(
            MetadataCleaner.clean(track.title),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 12,
              fontWeight: isCurrent ? FontWeight.w800 : FontWeight.w600,
              color: isCurrent ? colors.primary : colors.foreground,
            ),
          ),
          subtitle: Text(
            MultiArtistParser.parse(
              MetadataCleaner.clean(track.artist),
            ).firstOrNull ??
                MetadataCleaner.clean(track.artist),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 10,
              color: colors.mutedForeground,
            ),
          ),
          suffix: isCurrent
              ? Icon(
                  FLucideIcons.playCircle,
                  size: 14,
                  color: colors.primary,
                )
              : null,
          selected: isCurrent,
          onPress: () => controller.playAt(index),
        );
      },
    );
  }
}
