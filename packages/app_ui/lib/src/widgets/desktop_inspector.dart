import 'package:app_ui/src/player_controller.dart';
import 'package:app_ui/src/widgets/glass_surface.dart';
import 'package:app_ui/src/widgets/lyrics_view.dart';
import 'package:app_ui/src/widgets/signal_path_panel.dart';
import 'package:app_ui/src/widgets/track_artwork.dart';
import 'package:app_ui/src/widgets/up_next_queue_sheet.dart';
import 'package:core_domain/core_domain.dart';
import 'package:flutter/widgets.dart';
import 'package:forui/forui.dart';

/// Desktop inspector panel showing Lyrics, Up Next, and Signal Path (Info)
/// beside main content on breakpoints ≥840dp.
class DesktopInspector extends StatefulWidget {
  const DesktopInspector({
    required this.controller,
    this.tabNotifier,
    this.onClose,
    this.onOpenAlbum,
    super.key,
  });

  final PlayerController controller;
  final ValueNotifier<int>? tabNotifier;
  final VoidCallback? onClose;
  final void Function(String albumTitle, List<Track> tracks)? onOpenAlbum;

  @override
  State<DesktopInspector> createState() => _DesktopInspectorState();
}

class _DesktopInspectorState extends State<DesktopInspector> {
  late ValueNotifier<int> _tabNotifier;
  late bool _ownsNotifier;

  @override
  void initState() {
    super.initState();
    _ownsNotifier = widget.tabNotifier == null;
    _tabNotifier = widget.tabNotifier ?? ValueNotifier<int>(0);
    _tabNotifier.addListener(_onTabChanged);
  }

  @override
  void didUpdateWidget(DesktopInspector oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.tabNotifier != widget.tabNotifier) {
      _tabNotifier.removeListener(_onTabChanged);
      if (_ownsNotifier) {
        _tabNotifier.dispose();
      }
      _ownsNotifier = widget.tabNotifier == null;
      _tabNotifier = widget.tabNotifier ?? ValueNotifier<int>(0);
      _tabNotifier.addListener(_onTabChanged);
    }
  }

  void _onTabChanged() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _tabNotifier.removeListener(_onTabChanged);
    if (_ownsNotifier) {
      _tabNotifier.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.theme.colors;
    final activeTab = _tabNotifier.value.clamp(0, 2);

    return GlassSurface(
      key: const Key('desktop_inspector'),
      borderRadius: BorderRadius.circular(0),
      opacity: 0.88,
      accentBorderColor: colors.border.withValues(alpha: 0.5),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.fromLTRB(16, 12, 12, 8),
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
                  onPress: widget.onClose,
                  child: const Icon(FLucideIcons.chevronRight, size: 14),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Container(
              key: const Key('inspector_tabs'),
              padding: const EdgeInsets.all(3),
              decoration: BoxDecoration(
                color: colors.secondary.withValues(alpha: 0.35),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                children: [
                  _tabButton(
                    key: const Key('inspector_tab_lyrics'),
                    label: 'Lyrics',
                    icon: FLucideIcons.quote,
                    selected: activeTab == 0,
                    onPress: () => _tabNotifier.value = 0,
                  ),
                  const SizedBox(width: 4),
                  _tabButton(
                    key: const Key('inspector_tab_queue'),
                    label: 'Up Next',
                    icon: FLucideIcons.listMusic,
                    selected: activeTab == 1,
                    onPress: () => _tabNotifier.value = 1,
                  ),
                  const SizedBox(width: 4),
                  _tabButton(
                    key: const Key('inspector_tab_info'),
                    label: 'Info',
                    icon: FLucideIcons.activity,
                    selected: activeTab == 2,
                    onPress: () => _tabNotifier.value = 2,
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: KeyedSubtree(
              key: const Key('inspector_content'),
              child: ListenableBuilder(
                listenable: widget.controller,
                builder: (context, _) {
                  return switch (activeTab) {
                    0 => _lyricsTab(context),
                    1 => UpNextQueueBody(
                      controller: widget.controller,
                      onOpenAlbum: widget.onOpenAlbum,
                    ),
                    _ => _infoTab(context),
                  };
                },
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _tabButton({
    required Key key,
    required String label,
    required IconData icon,
    required bool selected,
    required VoidCallback onPress,
  }) {
    final colors = context.theme.colors;
    return Expanded(
      child: FTappable(
        key: key,
        onPress: onPress,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 7),
          decoration: BoxDecoration(
            color: selected ? colors.primary : const Color(0x00000000),
            borderRadius: BorderRadius.circular(8),
          ),
          alignment: Alignment.center,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  icon,
                  size: 13,
                  color: selected
                      ? colors.primaryForeground
                      : colors.foreground,
                ),
                const SizedBox(width: 4),
                Text(
                  label,
                  maxLines: 1,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                    color: selected
                        ? colors.primaryForeground
                        : colors.foreground,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _lyricsTab(BuildContext context) {
    final track = widget.controller.currentTrack;
    final lyrics = widget.controller.currentLyrics;
    final colors = context.theme.colors;
    if (track == null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Text(
            'No track playing',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 13, color: colors.mutedForeground),
          ),
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 4, 12, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            key: const Key('desktop_lyrics_hero_header'),
            margin: const EdgeInsets.only(bottom: 8),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            decoration: BoxDecoration(
              color: const Color(0xFF13151A),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: const Color(0xFF242832)),
            ),
            child: Row(
              children: [
                TrackArtwork(
                  uri: widget.controller.resolvedArtworkUri(track),
                  thumbnailUri: widget.controller.resolvedThumbnailUri(track),
                  size: 36,
                  borderRadius: 6,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        MetadataCleaner.clean(track.title),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 1),
                      Text(
                        MetadataCleaner.clean(track.artist),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 11,
                          color: colors.mutedForeground,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: ValueListenableBuilder<PlaybackSnapshot>(
              valueListenable: widget.controller.playbackListenable,
              builder: (context, snapshot, _) {
                return LyricsView(
                  lyrics: lyrics,
                  position: snapshot.position,
                  trackDuration: track.duration,
                  offset: widget.controller.lyricOffset,
                  onNudgeOffset: widget.controller.nudgeLyricOffset,
                  onResetOffset: widget.controller.resetLyricOffset,
                  onSeekToLine: widget.controller.seek,
                  displayMode: widget.controller.lyricsDisplayMode,
                  onDisplayModeChanged: widget.controller.setLyricsDisplayMode,
                  textSize: 0.85,
                  isSmallScreen: true,
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _infoTab(BuildContext context) {
    final track = widget.controller.currentTrack;
    if (track == null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Text(
            'Play a track to inspect its signal path',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 13,
              color: context.theme.colors.mutedForeground,
            ),
          ),
        ),
      );
    }
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(12, 4, 12, 16),
      child: SignalPathPanel(controller: widget.controller, track: track),
    );
  }
}
