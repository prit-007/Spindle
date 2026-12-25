import 'dart:async';

import 'package:core_domain/core_domain.dart';
import 'package:flutter/widgets.dart';
import 'package:forui/forui.dart';

import 'package:app_ui/src/player_controller.dart';
import 'package:app_ui/src/widgets/glass_surface.dart';
import 'package:app_ui/src/widgets/track_artwork.dart';

/// Listening history screen.
///
/// Shows recent playback events grouped by month, with search, sort
/// direction, single-entry play, and per-entry removal with undo.
class HistoryView extends StatefulWidget {
  const HistoryView({
    required this.controller,
    this.onOpenAlbum,
    super.key,
  });

  final PlayerController controller;
  final void Function(String albumTitle, List<Track> tracks)? onOpenAlbum;

  @override
  State<HistoryView> createState() => _HistoryViewState();
}

class _HistoryViewState extends State<HistoryView> {
  static const int _pageSize = 30;

  final ScrollController _scrollController = ScrollController();
  final TextEditingController _queryController = TextEditingController();
  String _query = '';
  _HistorySort _sort = _HistorySort.recent;
  bool _ascending = false;
  bool _loading = false;
  bool _hasMore = true;
  final List<PlayHistoryEntry> _entries = <PlayHistoryEntry>[];
  final Set<String> _selectedIds = <String>{};
  bool _selectionMode = false;

  @override
  void initState() {
    super.initState();
    _load();
    _queryController.addListener(() {
      setState(() => _query = _queryController.text.trim());
    });
  }

  @override
  void dispose() {
    _scrollController.dispose();
    _queryController.dispose();
    super.dispose();
  }

  Future<void> _load({bool refresh = false}) async {
    if (_loading || (!refresh && !_hasMore)) return;
    setState(() {
      _loading = true;
      if (refresh) {
        _entries.clear();
        _hasMore = true;
      }
    });
    try {
      final page = await widget.controller.playHistoryRepository
          ?.recentPlays(limit: _pageSize);
      if (!mounted) return;
      final fetched = page ?? const <PlayHistoryEntry>[];
      setState(() {
        if (refresh) {
          _entries
            ..clear()
            ..addAll(fetched.where(_matchesQuery));
        } else {
          _entries.addAll(fetched.where(_matchesQuery));
        }
        _hasMore = fetched.length >= _pageSize;
        _loading = false;
      });
    } catch (error, stack) {
      widget.controller.logger.warning(
        'History: failed to load entries',
        error,
        stack,
      );
      if (mounted) setState(() => _loading = false);
    }
  }

  bool _matchesQuery(PlayHistoryEntry entry) {
    if (_query.isEmpty) return true;
    final track = _trackForEntry(entry);
    final needle = _query.toLowerCase();
    return [entry.trackId, if (track != null) track.title, if (track != null) track.artist, if (track != null) track.album ?? ''].any(
      (s) => s.toLowerCase().contains(needle),
    );
  }

  List<PlayHistoryEntry> _sortedEntries(List<PlayHistoryEntry> entries) {
    final copy = List<PlayHistoryEntry>.of(entries);
    copy.sort((a, b) {
      final cmp = b.playedAt.compareTo(a.playedAt);
      return _ascending ? -cmp : cmp;
    });
    return copy;
  }

  List<({String month, List<PlayHistoryEntry> entries})> _groupedEntries(
    List<PlayHistoryEntry> entries,
  ) {
    final groups = <String, List<PlayHistoryEntry>>{};
    final order = <String>[];
    for (final e in _sortedEntries(entries)) {
      final key = _monthKey(e.playedAt);
      if (groups.putIfAbsent(key, () => <PlayHistoryEntry>[]).isEmpty) {
        order.add(key);
      }
      groups[key]!.add(e);
    }
    return order.map((k) => (month: k, entries: groups[k]!)).toList();
  }

  String _monthKey(DateTime playedAt) {
    final now = DateTime.now();
    final diff = now.difference(playedAt).inDays;
    if (diff == 0) return 'Today';
    if (diff == 1) return 'Yesterday';
    if (diff < 7) return _weekday(playedAt.weekday);
    return _monthName(playedAt.month, playedAt.year);
  }

  String _weekday(int w) => switch (w) {
        1 => 'Monday',
        2 => 'Tuesday',
        3 => 'Wednesday',
        4 => 'Thursday',
        5 => 'Friday',
        6 => 'Saturday',
        _ => 'Sunday',
      };

  String _monthName(int m, int y) => switch (m) {
        1 => 'January $y',
        2 => 'February $y',
        3 => 'March $y',
        4 => 'April $y',
        5 => 'May $y',
        6 => 'June $y',
        7 => 'July $y',
        8 => 'August $y',
        9 => 'September $y',
        10 => 'October $y',
        11 => 'November $y',
        _ => 'December $y',
      };

  Track? _trackForEntry(PlayHistoryEntry entry) {
    for (final t in widget.controller.libraryTracks) {
      if (t.id == entry.trackId) return t;
    }
    return null;
  }

  void _toggleSelect(String id) {
    setState(() {
      _selectionMode = true;
      if (_selectedIds.contains(id)) {
        _selectedIds.remove(id);
      } else {
        _selectedIds.add(id);
      }
      if (_selectedIds.isEmpty) _selectionMode = false;
    });
  }

  void _selectAll(bool select) {
    setState(() {
      _selectionMode = true;
      if (select) {
        _selectedIds
          ..clear()
          ..addAll(_entries.map((e) => e.trackId));
      } else {
        _selectedIds.clear();
        _selectionMode = false;
      }
    });
  }

  Future<void> _removeEntry(PlayHistoryEntry entry) async {
    final index = _entries.indexWhere((e) => e.trackId == entry.trackId);
    if (index < 0) return;
    setState(() {
      _entries.removeAt(index);
    });
  }

  void _clearSelection() {
    setState(() {
      _selectedIds.clear();
      _selectionMode = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.controller,
      builder: (context, _) {
        final entries = _groupedEntries(_entries);
        final colors = context.theme.colors;
        final accent = widget.controller.activeAccentColor(colors.primary);
        return Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1020),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                GlassSurface(
                  key: const Key('history_hero_banner'),
                  borderRadius: BorderRadius.circular(18),
                  accentBorderColor: accent,
                  opacity: 0.72,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          const Icon(
                            FLucideIcons.clock,
                            size: 20,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'History',
                                  style: TextStyle(
                                    fontSize: 18,
                                    fontWeight: FontWeight.w800,
                                    color: colors.foreground,
                                  ),
                                ),
                                Text(
                                  '${_entries.length} played ${_entries.length == 1 ? 'track' : 'tracks'}',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: colors.mutedForeground,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (_selectionMode) ...[
                            const SizedBox(width: 10),
                            Expanded(
                              child: Wrap(
                                alignment: WrapAlignment.end,
                                spacing: 8,
                                children: [
                                  FButton(
                                    key: const Key('history_select_all_btn'),
                                    variant: FButtonVariant.outline,
                                    size: FButtonSizeVariant.xs,
                                    onPress: () => _selectAll(true),
                                    child: const Text('Select all'),
                                  ),
                                  FButton(
                                    key: const Key('history_clear_selection_btn'),
                                    variant: FButtonVariant.outline,
                                    size: FButtonSizeVariant.xs,
                                    onPress: _clearSelection,
                                    child: const Text('Clear'),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          FTextField(
                            key: const Key('history_search_field'),
                            control: FTextFieldControl.managed(
                              controller: _queryController,
                              onChange: (_) => setState(() {}),
                            ),
                            hint: 'Search history',
                            prefixBuilder: (context, style, variants) =>
                                FTextField.prefixIconBuilder(
                              context,
                              style,
                              variants,
                              const Icon(FLucideIcons.search, size: 16),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Wrap(
                            spacing: 4,
                            children: [
                              _sortChip(
                                'Recent',
                                _HistorySort.recent,
                                accent,
                              ),
                              _sortChip(
                                'Played most',
                                _HistorySort.count,
                                accent,
                              ),
                            ],
                          ),
                          if (_ascending)
                            FButton.icon(
                              key: const Key('history_sort_direction_btn'),
                              variant: FButtonVariant.outline,
                              size: FButtonSizeVariant.xs,
                              onPress: () =>
                                  setState(() => _ascending = !_ascending),
                              child: const Icon(
                                FLucideIcons.arrowUpZA,
                                size: 14,
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                if (_query.isNotEmpty && _entries.isEmpty)
                  _emptyState(
                    colors,
                    'No history matches “$_query”',
                    'Try a different search.',
                  ),
                if (_query.isEmpty && _entries.isEmpty)
                  _emptyState(
                    colors,
                    'No listening history yet',
                    'Play some music to build your history.',
                  ),
                if (_entries.isNotEmpty)
                  Expanded(
                    child: ListView.builder(
                      controller: _scrollController,
                      itemCount: entries.length + (_loading ? 1 : 0),
                      itemBuilder: (context, index) {
                        if (_loading && index == entries.length) {
                          return const Padding(
                            padding: EdgeInsets.all(16),
                            child: Center(
                              child: FCircularProgress.loader(size: .xs),
                            ),
                          );
                        }
                        final group = entries[index];
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Padding(
                              padding: const EdgeInsets.fromLTRB(16, 12, 16, 6),
                              child: Text(
                                group.month,
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: 0.6,
                                  color: colors.mutedForeground,
                                ),
                              ),
                            ),
                            ...group.entries.map((entry) {
                              final track = _trackForEntry(entry);
                              final isSelected = _selectedIds.contains(
                                entry.trackId,
                              );
                              return _historyRow(
                                context,
                                entry,
                                track,
                                isSelected,
                                colors,
                                accent,
                              );
                            }),
                          ],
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

  Widget _sortChip(String label, _HistorySort sort, Color accent) {
    final selected = _sort == sort;
    return FButton(
      key: Key('history_sort_${label.toLowerCase()}'),
      size: FButtonSizeVariant.xs,
      mainAxisSize: MainAxisSize.min,
      variant: selected ? FButtonVariant.primary : FButtonVariant.outline,
      onPress: () {
        if (_sort == sort) {
          setState(() => _ascending = !_ascending);
        } else {
          setState(() {
            _sort = sort;
            _ascending = false;
          });
        }
      },
      child: Text(label),
    );
  }

  Widget _historyRow(
    BuildContext context,
    PlayHistoryEntry entry,
    Track? track,
    bool isSelected,
    FColors colors,
    Color accent,
  ) {
    final libraryIndex = track == null
        ? -1
        : widget.controller.libraryTracks.indexWhere((t) => t.id == track.id);
    return RepaintBoundary(
      child: FTile(
        key: Key('history_row_${entry.trackId}'),
        selected: isSelected,
        prefix: isSelected
            ? FCheckbox(
                key: Key('history_checkbox_${entry.trackId}'),
                value: true,
                onChange: (_) => _toggleSelect(entry.trackId),
              )
            : TrackArtwork(
                uri: track?.artworkUri,
                thumbnailUri: track?.thumbnailUri,
                size: 36,
                borderRadius: 6,
              ),
        title: Text(
          track?.title ?? entry.trackId,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontWeight: FontWeight.w600,
            color: libraryIndex >= 0 ? accent : colors.foreground,
          ),
        ),
        subtitle: Text(
          '${track?.artist ?? 'Unknown artist'} • ${_playedAtLabel(entry.playedAt)}',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 12,
            color: colors.mutedForeground,
          ),
        ),
        suffix: _selectionMode
            ? null
            : Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (track != null)
                    FButton.icon(
                      key: Key('history_play_${entry.trackId}'),
                      variant: FButtonVariant.ghost,
                      size: FButtonSizeVariant.xs,
                      onPress: () => libraryIndex >= 0
                          ? widget.controller.playTracks(
                              widget.controller.libraryTracks,
                              startIndex: libraryIndex,
                            )
                          : null,
                      child: const Icon(FLucideIcons.play, size: 14),
                    ),
                  FButton.icon(
                    key: Key('history_remove_${entry.trackId}'),
                    variant: FButtonVariant.ghost,
                    size: FButtonSizeVariant.xs,
                    onPress: () => _removeEntry(entry),
                    child: const Icon(FLucideIcons.trash2, size: 14),
                  ),
                ],
              ),
        onLongPress: track != null
            ? () => _toggleSelect(entry.trackId)
            : null,
      ),
    );
  }

  String _playedAtLabel(DateTime playedAt) {
    final now = DateTime.now();
    final diff = now.difference(playedAt);
    final minutes = diff.inMinutes;
    if (minutes < 1) return 'just now';
    if (minutes < 60) return '$minutes min ago';
    final hours = diff.inHours;
    if (hours < 24) return '$hours h ago';
    final days = diff.inDays;
    if (days < 7) return '$days d ago';
    return '${playedAt.day}/${playedAt.month}/${playedAt.year}';
  }

  Widget _emptyState(FColors colors, String title, String subtitle) {
    return Expanded(
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              FLucideIcons.clock,
              size: 56,
              color: colors.mutedForeground.withValues(alpha: 0.5),
            ),
            const SizedBox(height: 12),
            Text(
              title,
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w700,
                color: colors.foreground,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              subtitle,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 13,
                color: colors.mutedForeground,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

enum _HistorySort { recent, count }
