import 'dart:async';

import 'package:core_domain/core_domain.dart';
import 'package:flutter/widgets.dart';
import 'package:forui/forui.dart';

import 'package:app_ui/src/player_controller.dart';
import 'package:app_ui/src/widgets/track_artwork.dart';

enum _SearchScope {
  all('All'),
  offline('Offline'),
  online('Online');

  const _SearchScope(this.label);

  final String label;
}

class SearchView extends StatefulWidget {
  const SearchView({required this.controller, super.key});

  final PlayerController controller;

  @override
  State<SearchView> createState() => _SearchViewState();
}

class _SearchViewState extends State<SearchView> {
  final TextEditingController _textController = TextEditingController();
  String _query = '';
  _SearchScope _scope = _SearchScope.all;
  List<Track> _localResults = const [];
  List<Track> _onlineResults = const [];
  int _searchGeneration = 0;

  @override
  void initState() {
    super.initState();
    _localResults = _defaultOffline();
    _onlineResults = widget.controller.suggestedTracks;
  }

  @override
  void dispose() {
    _textController.dispose();
    super.dispose();
  }

  List<Track> _defaultOffline() {
    final ai = widget.controller.aiRecommendations;
    final lib = widget.controller.libraryTracks;
    if (ai.isEmpty) return lib;
    final seen = <String>{for (final t in ai) t.id};
    return [
      ...ai,
      for (final t in lib)
        if (seen.add(t.id)) t,
    ];
  }

  void _onQueryChanged(String value) {
    _query = value;
    final generation = ++_searchGeneration;
    if (value.trim().isEmpty) {
      setState(() {
        _localResults = _defaultOffline();
        _onlineResults = widget.controller.suggestedTracks;
      });
      return;
    }
    setState(() {
      _localResults = widget.controller.searchLibrary(value);
    });
    unawaited(_runAsyncSearch(value, generation));
  }

  Future<void> _runAsyncSearch(String value, int generation) async {
    final local = _scope == _SearchScope.online
        ? const <Track>[]
        : await widget.controller.searchLibraryAsync(value);
    final online = _scope != _SearchScope.offline &&
            value.trim().length >= 2 &&
            widget.controller.onSearchPlugins != null
        ? await widget.controller.searchPlugins(value)
        : const <Track>[];
    if (!mounted || generation != _searchGeneration) {
      return;
    }
    setState(() {
      _localResults = local;
      _onlineResults = online;
    });
  }

  List<Track> _visibleResults() {
    return switch (_scope) {
      _SearchScope.offline => _localResults,
      _SearchScope.online => _onlineResults,
      _SearchScope.all => () {
          final seen = <String>{
            for (final t in _localResults) '${t.sourceId}:${t.id}',
          };
          return [
            ..._localResults,
            for (final t in _onlineResults)
              if (seen.add('${t.sourceId}:${t.id}')) t,
          ];
        }(),
    };
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.theme.colors;
    final results = _visibleResults();

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 960),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              FTextField(
                control: FTextFieldControl.managed(
                  controller: _textController,
                  onChange: (value) => _onQueryChanged(value.text),
                ),
                hint: 'Search offline library & online streams...',
                clearable: (value) => value.text.isNotEmpty,
                prefixBuilder: (context, style, variants) =>
                    FTextField.prefixIconBuilder(
                      context,
                      style,
                      variants,
                      const Icon(FLucideIcons.search),
                    ),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  for (final scope in _SearchScope.values)
                    FButton(
                      size: FButtonSizeVariant.xs,
                      mainAxisSize: MainAxisSize.min,
                      variant: _scope == scope
                          ? FButtonVariant.primary
                          : FButtonVariant.outline,
                      onPress: () {
                        setState(() => _scope = scope);
                        if (_query.trim().isNotEmpty) {
                          unawaited(
                            _runAsyncSearch(_query, ++_searchGeneration),
                          );
                        }
                      },
                      child: Text(scope.label),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              Expanded(
                child: results.isEmpty
                    ? Center(
                        child: Text(
                          'No matching tracks for "$_query".',
                          style: TextStyle(color: colors.mutedForeground),
                        ),
                      )
                    : ListView.separated(
                        itemCount: results.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 6),
                        itemBuilder: (context, index) {
                          final track = results[index];
                          return FTile(
                            title: Text(
                              track.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            subtitle: Text(
                              track.album == null
                                  ? track.artist
                                  : '${track.artist} • ${track.album}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            prefix: TrackArtwork(
                              uri: widget.controller.resolvedArtworkUri(track),
                              size: 42,
                              borderRadius: 10,
                              colorSeed: track.album ?? track.artist,
                            ),
                            details: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                if (track.sourceId != 'local') ...[
                                  FBadge(
                                    variant: FBadgeVariant.secondary,
                                    child: Text(track.sourceId.toUpperCase()),
                                  ),
                                  const SizedBox(width: 6),
                                ],
                                Text(_format(track.duration)),
                                const SizedBox(width: 4),
                                FPopoverMenu(
                                  menu: [
                                    FItemGroup(
                                      children: [
                                        FItem(
                                          prefix: const Icon(
                                            FLucideIcons.listPlus,
                                            size: 15,
                                          ),
                                          title: const Text('Play next'),
                                          onPress: () => widget.controller
                                              .playNext(track),
                                        ),
                                        FItem(
                                          prefix: const Icon(
                                            FLucideIcons.plus,
                                            size: 15,
                                          ),
                                          title: const Text('Add to queue'),
                                          onPress: () => widget.controller
                                              .addToQueue(track),
                                        ),
                                        FItem(
                                          prefix: const Icon(
                                            FLucideIcons.radio,
                                            size: 15,
                                          ),
                                          title: const Text('Start radio'),
                                          onPress: () => widget.controller
                                              .startRadio(seed: track),
                                        ),
                                      ],
                                    ),
                                  ],
                                  builder: (context, popoverController, _) =>
                                      FButton.icon(
                                        variant: FButtonVariant.ghost,
                                        size: FButtonSizeVariant.xs,
                                        onPress: popoverController.toggle,
                                        child: const Icon(
                                          FLucideIcons.ellipsisVertical,
                                          size: 16,
                                        ),
                                      ),
                                ),
                              ],
                            ),
                            onPress: () => widget.controller.playTrack(track),
                          );
                        },
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

String _format(Duration duration) {
  final minutes = duration.inMinutes;
  final seconds = duration.inSeconds.remainder(60).toString().padLeft(2, '0');
  return '$minutes:$seconds';
}
