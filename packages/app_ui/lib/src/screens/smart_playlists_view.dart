import 'package:core_domain/core_domain.dart';
import 'package:flutter/widgets.dart';
import 'package:forui/forui.dart';

import 'package:app_ui/src/player_controller.dart';

/// Smart Playlists manager: create, edit rules, delete, evaluate, and play.
class SmartPlaylistsView extends StatefulWidget {
  const SmartPlaylistsView({
    required this.controller,
    required this.initialPlaylists,
    this.onSave,
    this.onDelete,
    this.lastPlayedAt = const {},
    this.skipCounts = const {},
    this.addedAt = const {},
    super.key,
  });

  final PlayerController controller;
  final List<SmartPlaylist> initialPlaylists;
  final ValueChanged<SmartPlaylist>? onSave;
  final ValueChanged<String>? onDelete;
  final Map<String, DateTime> lastPlayedAt;
  final Map<String, int> skipCounts;
  final Map<String, DateTime> addedAt;

  @override
  State<SmartPlaylistsView> createState() => _SmartPlaylistsViewState();
}

class _SmartPlaylistsViewState extends State<SmartPlaylistsView> {
  late final List<SmartPlaylist> _playlists = List.of(widget.initialPlaylists);
  String? _selectedId;

  SmartPlaylist? get _selected {
    if (_playlists.isEmpty) return null;
    if (_selectedId == null) return _playlists.first;
    return _playlists.where((p) => p.id == _selectedId).firstOrNull ??
        _playlists.first;
  }

  void _createQuickPlaylist() {
    final next = SmartPlaylist(
      id: 'smart_${DateTime.now().microsecondsSinceEpoch}',
      name: 'Lossless Gems ${_playlists.length + 1}',
      rules: const [
        SmartPlaylistRule(type: SmartPlaylistRuleType.losslessOnly),
      ],
    );
    setState(() {
      _playlists.add(next);
      _selectedId = next.id;
    });
    widget.onSave?.call(next);
  }

  void _editSelectedRules() {
    final current = _selected;
    if (current == null) return;
    final updated = SmartPlaylist(
      id: current.id,
      name: current.name,
      rules: const [
        SmartPlaylistRule(type: SmartPlaylistRuleType.losslessOnly),
      ],
    );
    setState(() {
      final idx = _playlists.indexWhere((p) => p.id == current.id);
      if (idx >= 0) _playlists[idx] = updated;
    });
    widget.onSave?.call(updated);
  }

  void _deleteSelected() {
    final current = _selected;
    if (current == null) return;
    setState(() {
      _playlists.removeWhere((p) => p.id == current.id);
      _selectedId = _playlists.isEmpty ? null : _playlists.first.id;
    });
    widget.onDelete?.call(current.id);
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.theme.colors;
    final selected = _selected;
    final matches = selected == null
        ? const <Track>[]
        : SmartPlaylistEvaluator.evaluate(
            selected,
            widget.controller.libraryTracks,
            addedAt: widget.addedAt,
            lastPlayedAt: widget.lastPlayedAt,
            skipCounts: widget.skipCounts,
          );

    return FScaffold(
      header: FHeader.nested(
        title: const Text('Smart Playlists'),
        prefixes: [
          FHeaderAction.back(onPress: () => Navigator.of(context).maybePop()),
        ],
        suffixes: [
          FButton(
            key: const Key('smart_playlist_create_btn'),
            size: FButtonSizeVariant.sm,
            mainAxisSize: MainAxisSize.min,
            prefix: const Icon(FLucideIcons.plus, size: 15),
            onPress: _createQuickPlaylist,
            child: const Text('New'),
          ),
        ],
      ),
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (_playlists.isEmpty)
            const FAlert(
              title: Text('No smart playlists yet'),
              subtitle: Text(
                'Create a rule-based playlist to evaluate dynamically.',
              ),
            )
          else ...[
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final sp in _playlists)
                  FButton(
                    key: Key('smart_playlist_chip_${sp.id}'),
                    size: FButtonSizeVariant.xs,
                    mainAxisSize: MainAxisSize.min,
                    variant: selected?.id == sp.id
                        ? FButtonVariant.primary
                        : FButtonVariant.outline,
                    onPress: () => setState(() => _selectedId = sp.id),
                    child: Text(sp.name),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                FButton(
                  key: const Key('smart_playlist_play_btn'),
                  size: FButtonSizeVariant.sm,
                  mainAxisSize: MainAxisSize.min,
                  onPress: matches.isEmpty
                      ? null
                      : () => widget.controller.playTrack(matches.first),
                  child: Text('Play (${matches.length})'),
                ),
                const SizedBox(width: 8),
                FButton(
                  key: const Key('smart_playlist_delete_btn'),
                  size: FButtonSizeVariant.sm,
                  variant: FButtonVariant.outline,
                  mainAxisSize: MainAxisSize.min,
                  onPress: _deleteSelected,
                  child: const Text('Delete'),
                ),
              ],
            ),
            const SizedBox(height: 16),
            if (matches.isEmpty)
              FAlert(
                key: const Key('smart_playlist_empty_state'),
                title: const Text('No tracks match these rules'),
                subtitle: Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: FButton(
                    key: const Key('smart_playlist_edit_rules_btn'),
                    size: FButtonSizeVariant.xs,
                    variant: FButtonVariant.outline,
                    mainAxisSize: MainAxisSize.min,
                    onPress: _editSelectedRules,
                    child: const Text('Edit rules'),
                  ),
                ),
              )
            else
              RepaintBoundary(
                child: FTileGroup(
                  children: [
                    for (final t in matches)
                      FTile(
                        title: Text(t.title),
                        subtitle: Text(
                          t.artist,
                          style: TextStyle(color: colors.mutedForeground),
                        ),
                        onPress: () => widget.controller.playTrack(t),
                      ),
                  ],
                ),
              ),
          ],
        ],
      ),
    );
  }
}
