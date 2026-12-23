import 'dart:async';

import 'package:core_domain/core_domain.dart';
import 'package:flutter/widgets.dart';
import 'package:forui/forui.dart';

import 'package:app_ui/src/player_controller.dart';
import 'package:app_ui/src/widgets/glass_surface.dart';
import 'package:app_ui/src/widgets/track_artwork.dart';

/// Quick command & track launcher opened via Ctrl/Cmd+K.
class CommandPaletteDialog extends StatefulWidget {
  const CommandPaletteDialog({
    required this.controller,
    this.onOpenSearch,
    this.onOpenRadio,
    this.onOpenPlugins,
    this.onManageFolders,
    this.onToggleInspector,
    super.key,
  });

  final PlayerController controller;
  final VoidCallback? onOpenSearch;
  final VoidCallback? onOpenRadio;
  final VoidCallback? onOpenPlugins;
  final VoidCallback? onManageFolders;
  final VoidCallback? onToggleInspector;

  static Future<void> show(
    BuildContext context, {
    required PlayerController controller,
    VoidCallback? onOpenSearch,
    VoidCallback? onOpenRadio,
    VoidCallback? onOpenPlugins,
    VoidCallback? onManageFolders,
    VoidCallback? onToggleInspector,
  }) {
    return showFDialog<void>(
      context: context,
      builder: (context, style, animation) => CommandPaletteDialog(
        controller: controller,
        onOpenSearch: onOpenSearch,
        onOpenRadio: onOpenRadio,
        onOpenPlugins: onOpenPlugins,
        onManageFolders: onManageFolders,
        onToggleInspector: onToggleInspector,
      ),
    );
  }

  @override
  State<CommandPaletteDialog> createState() => _CommandPaletteDialogState();
}

class _CommandPaletteDialogState extends State<CommandPaletteDialog> {
  final TextEditingController _queryController = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _queryController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.theme.colors;
    final q = _query.trim().toLowerCase();

    final actions = <_PaletteAction>[
      _PaletteAction(
        id: 'play_pause',
        title: widget.controller.playback.isPlaying
            ? 'Pause Playback'
            : 'Resume Playback',
        subtitle: 'Transport control',
        icon: widget.controller.playback.isPlaying
            ? FLucideIcons.pause
            : FLucideIcons.play,
        onRun: () => unawaited(widget.controller.togglePlay()),
      ),
      _PaletteAction(
        id: 'start_radio',
        title: 'Start AI Radio',
        subtitle: 'Generate a personalized mix from your taste',
        icon: FLucideIcons.radio,
        onRun: () => unawaited(widget.controller.startRadio()),
      ),
      if (widget.controller.sleepTimerRemaining == null)
        _PaletteAction(
          id: 'sleep_30',
          title: 'Set 30m Sleep Timer',
          subtitle: 'Smoothly fade volume out after 30 minutes',
          icon: FLucideIcons.clock,
          onRun: () =>
              widget.controller.startSleepTimer(const Duration(minutes: 30)),
        )
      else
        _PaletteAction(
          id: 'sleep_cancel',
          title: 'Cancel Sleep Timer',
          subtitle: 'Stop active sleep countdown',
          icon: FLucideIcons.x,
          onRun: widget.controller.cancelSleepTimer,
        ),
      if (widget.controller.canRescanLibrary)
        _PaletteAction(
          id: 'rescan',
          title: 'Rescan Library',
          subtitle: 'Index new or updated local audio files',
          icon: FLucideIcons.refreshCw,
          onRun: () => unawaited(widget.controller.rescanLibrary()),
        ),
      if (widget.onOpenSearch != null)
        _PaletteAction(
          id: 'open_search',
          title: 'Open Full Search',
          subtitle: 'Search local library and streaming plugins',
          icon: FLucideIcons.search,
          onRun: widget.onOpenSearch!,
        ),
      if (widget.onOpenRadio != null)
        _PaletteAction(
          id: 'open_radio',
          title: 'Open Radio',
          subtitle: 'Browse live radio stations and streams',
          icon: FLucideIcons.radio,
          onRun: widget.onOpenRadio!,
        ),
      if (widget.onOpenPlugins != null)
        _PaletteAction(
          id: 'open_plugins',
          title: 'Open Plugins',
          subtitle: 'Manage streaming sources and repositories',
          icon: FLucideIcons.blocks,
          onRun: widget.onOpenPlugins!,
        ),
      if (widget.onManageFolders != null)
        _PaletteAction(
          id: 'manage_folders',
          title: 'Manage Music Folders',
          subtitle: 'Add, browse, remove, or rescan local folders',
          icon: FLucideIcons.folderSearch,
          onRun: widget.onManageFolders!,
        ),
      if (widget.onToggleInspector != null)
        _PaletteAction(
          id: 'toggle_inspector',
          title: 'Toggle Inspector Panel',
          subtitle: 'Show or hide lyrics, queue, and signal path (Ctrl+I)',
          icon: FLucideIcons.panelRight,
          onRun: widget.onToggleInspector!,
        ),
    ];

    final isCommandOnly = q.startsWith('>');
    final isEntityOnly = q.startsWith('@');
    final needle = (isCommandOnly || isEntityOnly) ? q.substring(1).trim() : q;

    final matchingActions = isEntityOnly
        ? const <_PaletteAction>[]
        : needle.isEmpty
        ? actions
        : actions
              .where(
                (a) =>
                    a.title.toLowerCase().contains(needle) ||
                    a.subtitle.toLowerCase().contains(needle),
              )
              .toList(growable: false);

    final matchingTracks = isCommandOnly
        ? const <Track>[]
        : q.isEmpty
        ? widget.controller.recentlyPlayed.take(4).toList(growable: false)
        : isEntityOnly
        ? widget.controller.libraryTracks
              .where(
                (t) =>
                    t.artist.toLowerCase().contains(needle) ||
                    (t.album?.toLowerCase().contains(needle) ?? false),
              )
              .take(8)
              .toList(growable: false)
        : widget.controller.libraryTracks
              .where(
                (t) =>
                    t.title.toLowerCase().contains(q) ||
                    t.artist.toLowerCase().contains(q) ||
                    (t.album?.toLowerCase().contains(q) ?? false),
              )
              .take(6)
              .toList(growable: false);

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 560, maxHeight: 520),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: GlassSurface(
            borderRadius: BorderRadius.circular(22),
            accentBorderColor: colors.primary,
            opacity: 0.94,
            padding: const EdgeInsets.all(16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Icon(FLucideIcons.search, size: 16, color: colors.primary),
                    const SizedBox(width: 8),
                    Expanded(
                      child: FTextField(
                        control: FTextFieldControl.managed(
                          controller: _queryController,
                          onChange: (value) =>
                              setState(() => _query = value.text),
                        ),
                        autofocus: true,
                        hint: 'Jump to track or run command...',
                      ),
                    ),
                    const SizedBox(width: 8),
                    FButton.icon(
                      variant: FButtonVariant.ghost,
                      size: FButtonSizeVariant.xs,
                      onPress: () => Navigator.of(context).pop(),
                      child: const Icon(FLucideIcons.x, size: 16),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Flexible(
                  child: ListView(
                    shrinkWrap: true,
                    children: [
                      if (matchingActions.isNotEmpty) ...[
                        Padding(
                          padding: const EdgeInsets.only(bottom: 6),
                          child: Text(
                            'ACTIONS',
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 1.2,
                              color: colors.mutedForeground,
                            ),
                          ),
                        ),
                        for (final action in matchingActions)
                          FTile(
                            prefix: Icon(action.icon, size: 16),
                            title: Text(action.title),
                            subtitle: Text(action.subtitle),
                            onPress: () {
                              widget.controller.logger.info(
                                'Command palette: ran "${action.title}"',
                              );
                              Navigator.of(context).pop();
                              action.onRun();
                            },
                          ),
                      ],
                      if (matchingTracks.isNotEmpty) ...[
                        Padding(
                          padding: const EdgeInsets.only(top: 10, bottom: 6),
                          child: Text(
                            'TRACKS',
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 1.2,
                              color: colors.mutedForeground,
                            ),
                          ),
                        ),
                        for (final track in matchingTracks)
                          FTile(
                            prefix: TrackArtwork(
                              uri: widget.controller.resolvedArtworkUri(track),
                              thumbnailUri: widget.controller
                                  .resolvedThumbnailUri(track),
                              size: 36,
                              borderRadius: 8,
                              colorSeed: track.album ?? track.title,
                            ),
                            title: Text(
                              track.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            subtitle: Text(
                              '${track.artist}${track.album != null ? ' • ${track.album}' : ''}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            onPress: () {
                              widget.controller.logger.info(
                                'Command palette: played track "${track.title}"',
                              );
                              Navigator.of(context).pop();
                              unawaited(widget.controller.playTrack(track));
                            },
                          ),
                      ],
                      if (matchingActions.isEmpty && matchingTracks.isEmpty)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 24),
                          child: Center(
                            child: Text(
                              'No matching commands or tracks',
                              style: TextStyle(color: colors.mutedForeground),
                            ),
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

class _PaletteAction {
  const _PaletteAction({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.onRun,
  });

  final String id;
  final String title;
  final String subtitle;
  final IconData icon;
  final VoidCallback onRun;
}
