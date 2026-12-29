import 'dart:async';

import 'package:core_domain/core_domain.dart';
import 'package:flutter/widgets.dart';
import 'package:forui/forui.dart';

import 'package:app_ui/src/player_controller.dart';
import 'package:app_ui/src/widgets/glass_surface.dart';
import 'package:app_ui/src/widgets/immersive_marquee.dart';
import 'package:app_ui/src/widgets/track_artwork.dart';
import 'package:app_ui/src/window_size_class.dart';

/// Live Radio screen — manages and plays live stream tracks ([isLiveStream]).
///
/// Provides a list of configured live radio stations with play/pause controls,
/// stream metadata (format, bitrate, sample rate), and add/remove station
/// actions. Live stream tracks are identified by [Track.isLiveStream].
///
/// Supports scanning external radio directories (e.g. Radio Browser API) via
/// plugin callbacks, with genre/country/bitrate filtering and one-tap add to
/// library.
class RadioScreen extends StatefulWidget {
  const RadioScreen({required this.controller, this.onFindTrack, super.key});

  final PlayerController controller;
  final ValueChanged<String>? onFindTrack;

  @override
  State<RadioScreen> createState() => _RadioScreenState();
}

class _RadioScreenState extends State<RadioScreen> {
  static const List<String> _quickGenres = <String>[
    'Favorites',
    'Trending',
    'Lo-Fi',
    'Jazz',
    'Classical',
    'Bollywood',
    'Ambient',
    'Electronic',
  ];

  static const List<({String label, String? code})> _regions = [
    (label: 'All Regions', code: null),
    (label: 'India', code: 'in'),
    (label: 'US', code: 'us'),
    (label: 'UK', code: 'gb'),
    (label: 'Germany', code: 'de'),
    (label: 'Japan', code: 'jp'),
    (label: 'France', code: 'fr'),
    (label: 'Brazil', code: 'br'),
  ];

  final _genreController = TextEditingController();
  final _countryController = TextEditingController();
  final _bitrateController = TextEditingController();
  final _manualNameController = TextEditingController();
  final _manualUrlController = TextEditingController();
  final _manualScanSourceController = TextEditingController();
  final Set<String> _favoriteIds = <String>{};
  String _selectedQuickPill = 'Trending';
  bool _filtersExpanded = true;
  bool _showManualEntry = false;
  String? _manualError;
  String? _scanGenre;
  String? _scanCountry;
  int? _scanBitrate;
  String? _scanError;
  bool _showScanResults = true;

  @override
  void initState() {
    super.initState();
    if (widget.controller.radioStations.isEmpty &&
        !widget.controller.isScanningRadio &&
        (widget.controller.onScanRadioStations != null ||
            widget.controller.onScanCustomRadioUrl != null)) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          unawaited(_scanRadioStations());
        }
      });
    }
  }

  @override
  void dispose() {
    _genreController.dispose();
    _countryController.dispose();
    _bitrateController.dispose();
    _manualNameController.dispose();
    _manualUrlController.dispose();
    _manualScanSourceController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([
        widget.controller.trackListenable,
        widget.controller.isPlayingListenable,
        widget.controller.libraryListenable,
      ]),
      builder: (context, _) {
        final liveTracks = widget.controller.libraryTracks
            .where((t) => t.isLiveStream)
            .toList(growable: false);
        final scanned = widget.controller.radioStations;
        final colors = context.theme.colors;
        final currentTrack = widget.controller.currentTrack;
        final isCurrentLive = currentTrack != null && currentTrack.isLiveStream;

        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            // Header
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Live Radio',
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w800,
                          color: colors.foreground,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Auto-scanned live stations and custom directories.',
                        style: TextStyle(
                          fontSize: 13,
                          color: colors.mutedForeground,
                        ),
                      ),
                    ],
                  ),
                ),
                FButton(
                  key: const Key('radio_add_manual_btn'),
                  variant: _showManualEntry
                      ? FButtonVariant.primary
                      : FButtonVariant.outline,
                  size: FButtonSizeVariant.xs,
                  prefix: const Icon(FLucideIcons.plus, size: 14),
                  onPress: () =>
                      setState(() => _showManualEntry = !_showManualEntry),
                  child: const Text('Add Manual'),
                ),
              ],
            ),
            const SizedBox(height: 16),

            if (_showManualEntry) ...[
              DecoratedBox(
                key: const Key('radio_manual_entry_panel'),
                decoration: BoxDecoration(
                  color: colors.secondary,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: colors.border, width: 1),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        'Add Stream or Scan Source',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: colors.foreground,
                        ),
                      ),
                      const SizedBox(height: 10),
                      FTextField(
                        key: const Key('radio_manual_name_field'),
                        control: FTextFieldControl.managed(
                          controller: _manualNameController,
                        ),
                        hint: 'Station name (e.g. Groove Salad)',
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                            child: FTextField(
                              key: const Key('radio_manual_url_field'),
                              control: FTextFieldControl.managed(
                                controller: _manualUrlController,
                              ),
                              hint: 'Stream URL (https://...)',
                            ),
                          ),
                          const SizedBox(width: 8),
                          FButton(
                            key: const Key('radio_manual_add_station_btn'),
                            variant: FButtonVariant.primary,
                            size: FButtonSizeVariant.sm,
                            onPress: _addManualStation,
                            child: const Text('Add & Play'),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: FTextField(
                              key: const Key('radio_manual_scan_url_field'),
                              control: FTextFieldControl.managed(
                                controller: _manualScanSourceController,
                              ),
                              hint: 'Scan directory URL (.m3u, .pls, JSON)',
                            ),
                          ),
                          const SizedBox(width: 8),
                          FButton(
                            key: const Key('radio_manual_add_source_btn'),
                            variant: FButtonVariant.outline,
                            size: FButtonSizeVariant.sm,
                            onPress: _addManualScanSource,
                            child: const Text('Add Source'),
                          ),
                        ],
                      ),
                      if (widget.controller.customRadioScanUrls.isNotEmpty) ...[
                        const SizedBox(height: 10),
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: [
                            for (final src
                                in widget.controller.customRadioScanUrls)
                              FButton(
                                variant: FButtonVariant.secondary,
                                size: FButtonSizeVariant.xs,
                                suffix: const Icon(FLucideIcons.x, size: 12),
                                onPress: () => widget.controller
                                    .removeCustomRadioScanUrl(src),
                                child: Text(
                                  src.host.isNotEmpty
                                      ? src.host
                                      : src.toString(),
                                ),
                              ),
                          ],
                        ),
                      ],
                      if (_manualError != null) ...[
                        const SizedBox(height: 8),
                        Text(
                          _manualError!,
                          style: TextStyle(
                            fontSize: 12,
                            color: colors.destructive,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),
            ],

            // ON AIR pinned banner
            if (currentTrack != null && currentTrack.isLiveStream) ...[
              _CurrentStreamCard(
                controller: widget.controller,
                track: currentTrack,
                onFindTrack: widget.onFindTrack,
              ),
              const SizedBox(height: 16),
            ],

            // 44dp Quick-Tune Genre Pill Strip
            SizedBox(
              height: 44,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: _quickGenres.length,
                separatorBuilder: (_, _) => const SizedBox(width: 8),
                itemBuilder: (context, index) {
                  final label = _quickGenres[index];
                  final selected = _selectedQuickPill == label;
                  return FButton(
                    key: Key('radio_genre_pill_${label.toLowerCase()}'),
                    variant: selected
                        ? FButtonVariant.primary
                        : FButtonVariant.outline,
                    size: FButtonSizeVariant.sm,
                    onPress: () {
                      setState(() {
                        _selectedQuickPill = label;
                        if (label != 'Favorites' && label != 'Trending') {
                          _scanGenre = label.toLowerCase();
                          _genreController.text = _scanGenre!;
                        } else if (label == 'Trending') {
                          _scanGenre = null;
                          _genreController.clear();
                        }
                      });
                      if (label != 'Favorites') {
                        unawaited(_scanRadioStations());
                      }
                    },
                    child: Text(label),
                  );
                },
              ),
            ),
            const SizedBox(height: 8),

            // 38dp Quick Region / Country Selector
            SizedBox(
              height: 38,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: _regions.length,
                separatorBuilder: (_, _) => const SizedBox(width: 8),
                itemBuilder: (context, index) {
                  final region = _regions[index];
                  final selected =
                      (_scanCountry?.toLowerCase() ?? '') ==
                      (region.code ?? '');
                  return FButton(
                    key: Key('radio_region_${region.code ?? 'all'}'),
                    variant: selected
                        ? FButtonVariant.secondary
                        : FButtonVariant.ghost,
                    size: FButtonSizeVariant.xs,
                    onPress: () {
                      setState(() {
                        _scanCountry = region.code;
                        if (region.code == null) {
                          _countryController.clear();
                        } else {
                          _countryController.text = region.code!;
                        }
                      });
                      unawaited(_scanRadioStations());
                    },
                    child: Text(region.label),
                  );
                },
              ),
            ),
            const SizedBox(height: 12),

            // Station scanning section (FCollapsible filter drawer)
            _ScanControls(
              controller: widget.controller,
              expanded: _filtersExpanded,
              onToggleExpanded: () =>
                  setState(() => _filtersExpanded = !_filtersExpanded),
              isScanning: widget.controller.isScanningRadio,
              genre: _scanGenre,
              country: _scanCountry,
              bitrate: _scanBitrate,
              genreController: _genreController,
              countryController: _countryController,
              bitrateController: _bitrateController,
              onScan: _scanRadioStations,
              onClearFilters: _clearScanFilters,
              onToggleResults: () =>
                  setState(() => _showScanResults = !_showScanResults),
              onGenreChanged: _updateScanGenre,
              onCountryChanged: _updateScanCountry,
              onBitrateChanged: _updateScanBitrate,
            ),
            if (_scanError != null) ...[
              const SizedBox(height: 8),
              Text(
                _scanError!,
                key: const Key('radio_scan_error'),
                style: TextStyle(fontSize: 12, color: colors.destructive),
              ),
            ],
            const SizedBox(height: 16),

            // Pinned Favorites strip
            if (_favoriteIds.isNotEmpty) ...[
              Text(
                'Pinned Favorites',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: colors.mutedForeground,
                ),
              ),
              const SizedBox(height: 8),
              SizedBox(
                height: 52,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: liveTracks
                      .where((t) => _favoriteIds.contains(t.id))
                      .length,
                  separatorBuilder: (_, _) => const SizedBox(width: 8),
                  itemBuilder: (context, idx) {
                    final favs = liveTracks
                        .where((t) => _favoriteIds.contains(t.id))
                        .toList(growable: false);
                    final fav = favs[idx];
                    return FButton(
                      variant: FButtonVariant.secondary,
                      size: FButtonSizeVariant.sm,
                      prefix: const Icon(FLucideIcons.star, size: 14),
                      onPress: () =>
                          unawaited(widget.controller.playTracks([fav])),
                      child: Text(
                        fav.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(height: 16),
            ],

            if (_showScanResults && scanned.isNotEmpty) ...[
              Text(
                'Scanned Stations (${scanned.length})',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: colors.mutedForeground,
                ),
              ),
              const SizedBox(height: 8),
              ...scanned.map(
                (track) => _ScanStationTile(
                  controller: widget.controller,
                  track: track,
                  isPlaying: isCurrentLive && currentTrack.id == track.id,
                ),
              ),
              const SizedBox(height: 16),
            ],

            // Station list
            Text(
              'Stations (${liveTracks.length})',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: colors.mutedForeground,
              ),
            ),
            const SizedBox(height: 8),

            if (liveTracks.isEmpty)
              Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      FLucideIcons.radioOff,
                      size: 48,
                      color: colors.mutedForeground,
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'No live radio stations configured.',
                      style: TextStyle(
                        fontSize: 14,
                        color: colors.mutedForeground,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Scan the radio directory above to discover stations, '
                      'or add tracks with isLiveStream enabled to your library.',
                      style: TextStyle(
                        fontSize: 12,
                        color: colors.mutedForeground,
                      ),
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
              )
            else
              LayoutBuilder(
                builder: (context, constraints) {
                  final layoutClass = consoleLayoutClassFor(
                    MediaQuery.sizeOf(context),
                  );
                  final isCompactLandscape =
                      layoutClass == ConsoleLayoutClass.compactLandscape;
                  final useGrid =
                      !isCompactLandscape && constraints.maxWidth >= 720;
                  final rowExtent = isCompactLandscape ? 60.0 : 68.0;
                  if (useGrid) {
                    final columns = constraints.maxWidth >= 1120 ? 3 : 2;
                    return GridView.builder(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      padding: EdgeInsets.zero,
                      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: columns,
                        crossAxisSpacing: 12,
                        mainAxisSpacing: 8,
                        mainAxisExtent: rowExtent,
                      ),
                      itemCount: liveTracks.length,
                      itemBuilder: (context, index) {
                        final track = liveTracks[index];
                        return _StationTile(
                          controller: widget.controller,
                          track: track,
                          isPlaying:
                              isCurrentLive && currentTrack.id == track.id,
                          isFavorite: _favoriteIds.contains(track.id),
                          onToggleFavorite: () {
                            setState(() {
                              if (!_favoriteIds.add(track.id)) {
                                _favoriteIds.remove(track.id);
                              }
                            });
                          },
                        );
                      },
                    );
                  }
                  return ListView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    padding: EdgeInsets.zero,
                    itemExtent: rowExtent,
                    itemCount: liveTracks.length,
                    itemBuilder: (context, index) {
                      final track = liveTracks[index];
                      return _StationTile(
                        controller: widget.controller,
                        track: track,
                        isPlaying: isCurrentLive && currentTrack.id == track.id,
                        isFavorite: _favoriteIds.contains(track.id),
                        onToggleFavorite: () {
                          setState(() {
                            if (!_favoriteIds.add(track.id)) {
                              _favoriteIds.remove(track.id);
                            }
                          });
                        },
                      );
                    },
                  );
                },
              ),

            const SizedBox(height: 24),

            // Info
            Text(
              'About Live Radio',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: colors.mutedForeground,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Live streams play continuously without a seekable position. '
              'Use the play/pause button to start or stop the stream. '
              'Station metadata (format, bitrate, sample rate) is shown '
              'when available from the track\'s indexed metadata.',
              style: TextStyle(
                fontSize: 12,
                color: colors.mutedForeground,
                height: 1.5,
              ),
            ),
          ],
        );
      },
    );
  }

  Future<void> _addManualStation() async {
    final uri = Uri.tryParse(_manualUrlController.text.trim());
    if (uri == null || !uri.hasScheme) {
      setState(() => _manualError = 'Enter a valid http/https stream URL.');
      return;
    }
    setState(() => _manualError = null);
    await widget.controller.addManualRadioStation(
      title: _manualNameController.text.trim(),
      streamUrl: uri,
    );
    _manualNameController.clear();
    _manualUrlController.clear();
  }

  Future<void> _addManualScanSource() async {
    final uri = Uri.tryParse(_manualScanSourceController.text.trim());
    if (uri == null || !uri.hasScheme) {
      setState(() => _manualError = 'Enter a valid directory URL.');
      return;
    }
    setState(() => _manualError = null);
    widget.controller.addCustomRadioScanUrl(uri);
    _manualScanSourceController.clear();
    await _scanRadioStations();
  }

  Future<void> _scanRadioStations() async {
    try {
      await widget.controller.scanRadioStations(
        genre: _scanGenre,
        country: _scanCountry,
        bitrate: _scanBitrate,
      );
      setState(() {
        _scanError = null;
        _showScanResults = true;
      });
    } catch (error) {
      widget.controller.logger.warning(
        'Radio: station scan failed (genre=$_scanGenre, '
        'country=$_scanCountry, bitrate=$_scanBitrate): $error',
      );
      setState(() => _scanError = 'Scan failed: $error');
    }
  }

  void _updateScanGenre(String text) {
    final trimmed = text.trim();
    setState(() {
      _scanGenre = trimmed.isEmpty ? null : trimmed;
      _scanError = null;
    });
  }

  void _updateScanCountry(String text) {
    final trimmed = text.trim();
    setState(() {
      _scanCountry = trimmed.isEmpty ? null : trimmed;
      _scanError = null;
    });
  }

  void _updateScanBitrate(String text) {
    setState(() {
      _scanBitrate = int.tryParse(text.trim());
      _scanError = null;
    });
  }

  void _clearScanFilters() {
    _genreController.clear();
    _countryController.clear();
    _bitrateController.clear();
    setState(() {
      _scanGenre = null;
      _scanCountry = null;
      _scanBitrate = null;
      _scanError = null;
    });
  }
}

/// Scan controls: filters + scan button.
class _ScanControls extends StatelessWidget {
  const _ScanControls({
    required this.controller,
    required this.expanded,
    required this.onToggleExpanded,
    required this.isScanning,
    required this.genre,
    required this.country,
    required this.bitrate,
    required this.genreController,
    required this.countryController,
    required this.bitrateController,
    required this.onScan,
    required this.onClearFilters,
    required this.onToggleResults,
    required this.onGenreChanged,
    required this.onCountryChanged,
    required this.onBitrateChanged,
  });

  final PlayerController controller;
  final bool expanded;
  final VoidCallback onToggleExpanded;
  final bool isScanning;
  final String? genre;
  final String? country;
  final int? bitrate;
  final TextEditingController genreController;
  final TextEditingController countryController;
  final TextEditingController bitrateController;
  final VoidCallback onScan;
  final VoidCallback onClearFilters;
  final VoidCallback onToggleResults;
  final ValueChanged<String> onGenreChanged;
  final ValueChanged<String> onCountryChanged;
  final ValueChanged<String> onBitrateChanged;

  @override
  Widget build(BuildContext context) {
    final colors = context.theme.colors;
    final hasFilters = genre != null || country != null || bitrate != null;

    return GlassSurface(
      borderRadius: BorderRadius.circular(16),
      accentBorderColor: colors.primary.withValues(alpha: 0.3),
      opacity: 0.72,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Scan Radio Directory',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: colors.foreground,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              GestureDetector(
                onTap: onToggleExpanded,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  child: Icon(
                    expanded
                        ? FLucideIcons.chevronUp
                        : FLucideIcons.slidersHorizontal,
                    size: 16,
                    color: colors.mutedForeground,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              GestureDetector(
                onTap: onToggleResults,
                child: Text(
                  isScanning ? 'Scanning…' : 'Results',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: colors.primary,
                  ),
                ),
              ),
            ],
          ),
          FCollapsible(
            value: expanded ? 1.0 : 0.0,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SizedBox(height: 12),
                LayoutBuilder(
                  builder: (context, constraints) {
                    final genreField = FTextField(
                      control: FTextFieldControl.managed(
                        controller: genreController,
                        onChange: (v) => onGenreChanged(v.text),
                      ),
                      hint: 'Genre (e.g. jazz, rock)',
                    );
                    final countryField = FTextField(
                      control: FTextFieldControl.managed(
                        controller: countryController,
                        onChange: (v) => onCountryChanged(v.text),
                      ),
                      hint: 'Country (e.g. us, uk)',
                    );
                    if (constraints.maxWidth < 460) {
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          genreField,
                          const SizedBox(height: 10),
                          countryField,
                        ],
                      );
                    }
                    return Row(
                      children: [
                        Expanded(child: genreField),
                        const SizedBox(width: 8),
                        Expanded(child: countryField),
                      ],
                    );
                  },
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: FTextField(
                        control: FTextFieldControl.managed(
                          controller: bitrateController,
                          onChange: (v) => onBitrateChanged(v.text),
                        ),
                        hint: 'Min bitrate (kbps)',
                      ),
                    ),
                    const SizedBox(width: 8),
                    SizedBox(
                      width: 88,
                      child: FButton(
                        key: const Key('radio_scan_btn'),
                        variant: FButtonVariant.primary,
                        onPress: isScanning ? null : onScan,
                        child: isScanning
                            ? const FCircularProgress()
                            : const Text('Scan'),
                      ),
                    ),
                  ],
                ),
                if (hasFilters) ...[
                  const SizedBox(height: 8),
                  Align(
                    alignment: Alignment.centerRight,
                    child: FButton(
                      variant: FButtonVariant.ghost,
                      onPress: onClearFilters,
                      child: const Text('Clear filters'),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Individual scanned station tile.
class _ScanStationTile extends StatelessWidget {
  const _ScanStationTile({
    required this.controller,
    required this.track,
    required this.isPlaying,
  });

  final PlayerController controller;
  final Track track;
  final bool isPlaying;

  @override
  Widget build(BuildContext context) {
    final colors = context.theme.colors;

    return FTile(
      key: Key('radio_scan_station_${track.id}'),
      prefix: TrackArtwork(
        uri: track.artworkUri,
        thumbnailUri: track.thumbnailUri,
        size: 44,
        borderRadius: 8,
        active: isPlaying,
        colorSeed: track.album ?? track.artist,
      ),
      title: Text(
        track.title,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w600,
          color: isPlaying ? colors.primary : colors.foreground,
        ),
      ),
      subtitle: track.artist.isNotEmpty
          ? Text(
              track.artist,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 12, color: colors.mutedForeground),
            )
          : null,
      suffix: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (track.format != null)
            Text(
              track.format!.toUpperCase(),
              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w700,
                color: colors.mutedForeground,
              ),
            ),
          const SizedBox(width: 8),
          FButton.icon(
            size: FButtonSizeVariant.xs,
            variant: isPlaying
                ? FButtonVariant.destructive
                : FButtonVariant.ghost,
            onPress: () {
              if (isPlaying) {
                unawaited(controller.togglePlay());
              } else {
                unawaited(controller.playTracks([track]));
              }
            },
            child: Icon(
              isPlaying ? FLucideIcons.stopCircle : FLucideIcons.playCircle,
              size: 14,
            ),
          ),
          const SizedBox(width: 8),
          FButton.icon(
            size: FButtonSizeVariant.xs,
            variant: FButtonVariant.outline,
            onPress: () async {
              await controller.addRadioStation(track);
            },
            child: const Icon(FLucideIcons.plus, size: 14),
          ),
        ],
      ),
      selected: isPlaying,
      onPress: () {
        unawaited(controller.playTracks([track]));
      },
    );
  }
}

/// Card showing the currently playing live stream.
class _CurrentStreamCard extends StatelessWidget {
  const _CurrentStreamCard({
    required this.controller,
    required this.track,
    this.onFindTrack,
  });

  final PlayerController controller;
  final Track track;
  final ValueChanged<String>? onFindTrack;

  Future<void> _saveIcyMatchOffline(String query) async {
    final search = controller.onSearchPlugins;
    if (search == null) return;
    final matches = await search(query);
    final candidate = matches
        .where((t) => !t.isLiveStream && t.sourceId != 'local')
        .firstOrNull;
    if (candidate != null) {
      await controller.downloadTrack(candidate);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.theme.colors;
    final isPlaying =
        controller.isPlaying && controller.currentTrack?.id == track.id;
    final icyText = track.artist.trim().isNotEmpty
        ? track.artist.trim()
        : 'LIVE STREAM';
    final isCompactLandscape =
        consoleLayoutClassFor(MediaQuery.sizeOf(context)) ==
        ConsoleLayoutClass.compactLandscape;

    if (isCompactLandscape) {
      return DecoratedBox(
        key: const Key('radio_on_air_banner'),
        decoration: BoxDecoration(
          color: colors.muted,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: colors.border, width: 1),
        ),
        child: SizedBox(
          height: 48,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Row(
              children: [
                Container(
                  width: 8,
                  height: 8,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: isPlaying ? colors.primary : colors.mutedForeground,
                  ),
                ),
                const SizedBox(width: 6),
                Text(
                  'ON AIR',
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.8,
                    color: colors.primary,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    '${track.title} • $icyText',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: colors.foreground,
                    ),
                  ),
                ),
                if (icyText != 'LIVE STREAM' && onFindTrack != null) ...[
                  const SizedBox(width: 8),
                  FButton(
                    key: const Key('radio_find_track_btn'),
                    size: FButtonSizeVariant.xs,
                    variant: FButtonVariant.outline,
                    onPress: () => onFindTrack!(icyText),
                    child: const Text('Find Track'),
                  ),
                ],
                if (icyText != 'LIVE STREAM' &&
                    controller.onSearchPlugins != null &&
                    controller.onDownloadTrack != null) ...[
                  const SizedBox(width: 6),
                  FButton(
                    key: const Key('radio_save_icy_btn'),
                    size: FButtonSizeVariant.xs,
                    variant: FButtonVariant.outline,
                    onPress: () => _saveIcyMatchOffline(icyText),
                    child: const Text('Save Track'),
                  ),
                ],
                const SizedBox(width: 6),
                FButton.icon(
                  variant: FButtonVariant.ghost,
                  onPress: () => controller.togglePlay(),
                  child: Icon(
                    isPlaying ? FLucideIcons.pause : FLucideIcons.play,
                    size: 16,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return DecoratedBox(
      key: const Key('radio_on_air_banner'),
      decoration: BoxDecoration(
        color: colors.muted,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: colors.border, width: 1),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 8,
                  height: 8,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: isPlaying ? colors.primary : colors.mutedForeground,
                  ),
                ),
                const SizedBox(width: 6),
                Text(
                  'ON AIR',
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.8,
                    color: colors.primary,
                  ),
                ),
                const Spacer(),
                if (icyText != 'LIVE STREAM' && onFindTrack != null)
                  FButton(
                    key: const Key('radio_find_track_btn'),
                    size: FButtonSizeVariant.xs,
                    variant: FButtonVariant.outline,
                    onPress: () => onFindTrack!(icyText),
                    child: const Text('Find Track'),
                  ),
                if (icyText != 'LIVE STREAM' &&
                    controller.onSearchPlugins != null &&
                    controller.onDownloadTrack != null) ...[
                  const SizedBox(width: 6),
                  FButton(
                    key: const Key('radio_save_icy_btn'),
                    size: FButtonSizeVariant.xs,
                    variant: FButtonVariant.outline,
                    onPress: () => _saveIcyMatchOffline(icyText),
                    child: const Text('Save Track'),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: colors.primary.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Icon(
                    FLucideIcons.radio,
                    color: colors.primary,
                    size: 20,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        track.title,
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                          color: colors.foreground,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 2),
                      ImmersiveMarquee(
                        text: icyText,
                        fadeColor: colors.muted,
                        style: TextStyle(
                          fontSize: 12,
                          color: colors.mutedForeground,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                FButton(
                  key: const Key('radio_play_pause_btn'),
                  size: FButtonSizeVariant.sm,
                  variant: isPlaying
                      ? FButtonVariant.destructive
                      : FButtonVariant.primary,
                  onPress: () {
                    if (isPlaying) {
                      unawaited(controller.togglePlay());
                    } else {
                      unawaited(controller.playTracks([track]));
                    }
                  },
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        isPlaying
                            ? FLucideIcons.stopCircle
                            : FLucideIcons.playCircle,
                        size: 14,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        isPlaying ? 'Stop' : 'Play',
                        style: const TextStyle(fontSize: 12),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                if (track.format != null)
                  _StreamInfoChip(
                    label: track.format!.toUpperCase(),
                    color: colors.primary,
                  ),
                if (track.bitrate != null)
                  _StreamInfoChip(
                    label: '${track.bitrate} kbps',
                    color: colors.primary,
                  ),
                if (track.sampleRate != null)
                  _StreamInfoChip(
                    label:
                        '${(track.sampleRate! / 1000).toStringAsFixed(track.sampleRate! % 1000 == 0 ? 0 : 1)} kHz',
                    color: colors.primary,
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Small info chip for stream metadata.
class _StreamInfoChip extends StatelessWidget {
  const _StreamInfoChip({required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.w700,
          color: color,
        ),
      ),
    );
  }
}

/// Individual station tile in the radio list.
class _StationTile extends StatelessWidget {
  const _StationTile({
    required this.controller,
    required this.track,
    required this.isPlaying,
    required this.isFavorite,
    required this.onToggleFavorite,
  });

  final PlayerController controller;
  final Track track;
  final bool isPlaying;
  final bool isFavorite;
  final VoidCallback onToggleFavorite;

  @override
  Widget build(BuildContext context) {
    final colors = context.theme.colors;
    final subtitle = [
      if ((track.genre ?? '').isNotEmpty) track.genre!,
      if (track.artist.isNotEmpty) track.artist,
    ].join(' • ');

    return SizedBox(
      key: Key('radio_station_${track.id}'),
      height: 68,
      child: Row(
        children: [
          Expanded(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => unawaited(controller.playTracks([track])),
              child: Row(
                children: [
                  TrackArtwork(
                    uri: track.artworkUri,
                    thumbnailUri: track.thumbnailUri,
                    size: 44,
                    borderRadius: 8,
                    active: isPlaying,
                    colorSeed: track.album ?? track.artist,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          track.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: isPlaying
                                ? colors.primary
                                : colors.foreground,
                          ),
                        ),
                        if (subtitle.isNotEmpty)
                          Text(
                            subtitle,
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
                ],
              ),
            ),
          ),
          if (track.bitrate != null) ...[
            const SizedBox(width: 6),
            Text(
              '${track.bitrate}k',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: colors.mutedForeground,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ] else if (track.format != null) ...[
            const SizedBox(width: 6),
            Text(
              track.format!.toUpperCase(),
              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w700,
                color: colors.mutedForeground,
              ),
            ),
          ],
          SizedBox(
            width: 48,
            height: 48,
            child: FButton.icon(
              variant: FButtonVariant.ghost,
              size: FButtonSizeVariant.xs,
              onPress: onToggleFavorite,
              child: Icon(
                FLucideIcons.star,
                size: 16,
                color: isFavorite ? colors.primary : colors.mutedForeground,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
