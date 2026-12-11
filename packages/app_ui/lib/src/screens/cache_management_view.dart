import 'package:core_domain/core_domain.dart';
import 'package:flutter/widgets.dart';
import 'package:forui/forui.dart';

import 'package:app_ui/src/player_controller.dart';
import 'package:app_ui/src/widgets/glass_surface.dart';

/// Cache Management screen — analyze storage and selectively clear caches.
///
/// Uses callback functions provided by the composition root to perform the
/// actual file I/O, keeping `app_ui` independent of `core_data` and `dart:io`.
class CacheManagementView extends StatefulWidget {
  const CacheManagementView({
    required this.controller,
    super.key,
  });

  final PlayerController controller;

  @override
  State<CacheManagementView> createState() => _CacheManagementViewState();
}

class _CacheManagementViewState extends State<CacheManagementView> {
  CacheStats? _stats;
  bool _loading = false;
  String? _statusMessage;
  bool _isSuccess = false;

  @override
  void initState() {
    super.initState();
    _analyzeStorage();
  }

  Future<void> _analyzeStorage() async {
    if (widget.controller.onAnalyzeStorage == null) return;
    setState(() {
      _loading = true;
      _statusMessage = null;
    });
    try {
      final stats = await widget.controller.onAnalyzeStorage!();
      if (mounted) setState(() => _stats = stats);
    } catch (e) {
      if (mounted) {
        setState(() {
          _statusMessage = 'Storage analysis failed: $e';
          _isSuccess = false;
        });
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _cleanOrphans() async {
    if (widget.controller.onCleanOrphans == null || _stats == null) return;
    setState(() {
      _loading = true;
      _statusMessage = null;
    });
    try {
      final freed = await widget.controller.onCleanOrphans!(_stats!);
      if (mounted) {
        setState(() {
          _loading = false;
          _statusMessage = 'Cleaned $freed bytes of orphaned cache files';
          _isSuccess = true;
        });
        await _analyzeStorage();
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _loading = false;
          _statusMessage = 'Orphan cleanup failed: $e';
          _isSuccess = false;
        });
      }
    }
  }

  Future<void> _clearArtworkCache() async {
    if (widget.controller.onClearArtworkCache == null) return;
    setState(() {
      _loading = true;
      _statusMessage = null;
    });
    try {
      await widget.controller.onClearArtworkCache!();
      if (mounted) {
        setState(() {
          _loading = false;
          _statusMessage = 'Artwork cache cleared';
          _isSuccess = true;
        });
        await _analyzeStorage();
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _loading = false;
          _statusMessage = 'Artwork cache clear failed: $e';
          _isSuccess = false;
        });
      }
    }
  }

  Future<void> _clearLyricsCache() async {
    if (widget.controller.onClearLyricsCache == null) return;
    setState(() {
      _loading = true;
      _statusMessage = null;
    });
    try {
      await widget.controller.onClearLyricsCache!();
      if (mounted) {
        setState(() {
          _loading = false;
          _statusMessage = 'Lyrics cache cleared';
          _isSuccess = true;
        });
        await _analyzeStorage();
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _loading = false;
          _statusMessage = 'Lyrics cache clear failed: $e';
          _isSuccess = false;
        });
      }
    }
  }

  String _formatBytes(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
    if (bytes < 1024 * 1024 * 1024) {
      return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
    }
    return '${(bytes / (1024 * 1024 * 1024)).toStringAsFixed(2)} GB';
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.theme.colors;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        // Header
        Text(
          'Cache Management',
          style: TextStyle(
            fontSize: 24,
            fontWeight: FontWeight.w800,
            color: colors.foreground,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          'Analyze storage usage and selectively clear caches to free disk space.',
          style: TextStyle(
            fontSize: 13,
            color: colors.mutedForeground,
          ),
        ),
        const SizedBox(height: 24),

        // Loading state
        if (_loading) ...[
          const Center(
            child: Padding(
              padding: EdgeInsets.all(48),
              child: FCircularProgress(),
            ),
          ),
          const SizedBox(height: 24),
        ],

        // Storage breakdown
        if (_stats != null) ...[
          Text(
            'Storage Breakdown',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w700,
              color: colors.foreground,
            ),
          ),
          const SizedBox(height: 16),
          GlassSurface(
            borderRadius: BorderRadius.circular(20),
            opacity: 0.72,
            padding: const EdgeInsets.all(24),
            child: Column(
              children: [
                _StatRow(
                  label: 'Library Media',
                  value: _formatBytes(_stats!.libraryBytes),
                  color: colors.primary,
                ),
                const SizedBox(height: 10),
                _StatRow(
                  label: 'Stream Cache',
                  value: _formatBytes(_stats!.streamCacheBytes),
                  color: colors.secondary,
                ),
                const SizedBox(height: 10),
                _StatRow(
                  label: 'Artwork Cache',
                  value: _formatBytes(_stats!.artworkCacheBytes),
                  color: colors.primary,
                ),
                const SizedBox(height: 10),
                _StatRow(
                  label: 'Orphaned Files',
                  value: '${_formatBytes(_stats!.orphanBytes)} (${_stats!.orphanCount} files)',
                  color: colors.destructive,
                ),
                Container(
                  height: 1,
                  decoration: BoxDecoration(
                    border: Border(
                      top: BorderSide(
                        color: colors.border.withValues(alpha: 0.3),
                      ),
                    ),
                  ),
                ),
                _StatRow(
                  label: 'Total Cache',
                  value: _formatBytes(_stats!.cacheBytes),
                  color: colors.foreground,
                  isBold: true,
                ),
                const SizedBox(height: 8),
                _StatRow(
                  label: 'Grand Total',
                  value: _formatBytes(_stats!.totalBytes),
                  color: colors.mutedForeground,
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),

          // Cache actions
          GlassSurface(
            borderRadius: BorderRadius.circular(20),
            opacity: 0.72,
            padding: const EdgeInsets.all(24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Cache Actions',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: colors.foreground,
                  ),
                ),
                const SizedBox(height: 16),
                if (_statusMessage != null) ...[
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: (_isSuccess
                              ? colors.primary
                              : colors.destructive)
                          .withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: (_isSuccess
                              ? colors.primary
                              : colors.destructive)
                          .withValues(alpha: 0.3),
                      ),
                    ),
                    child: Text(
                      _statusMessage!,
                      style: TextStyle(
                        fontSize: 13,
                        color: (_isSuccess
                                ? colors.primary
                                : colors.destructive)
                            .withValues(alpha: 0.8),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                ],
                SizedBox(
                  width: double.infinity,
                  child: FButton(
                    key: const Key('cache_clean_orphans_btn'),
                    variant: FButtonVariant.outline,
                    onPress: _loading ? null : _cleanOrphans,
                    child: _loading
                        ? const SizedBox(
                            height: 20,
                            width: 20,
                            child: FCircularProgress(),
                          )
                        : const Text('Clean Orphaned Files'),
                  ),
                ),
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: FButton(
                    key: const Key('cache_clear_artwork_btn'),
                    variant: FButtonVariant.outline,
                    onPress: _loading ? null : _clearArtworkCache,
                    child: _loading
                        ? const SizedBox(
                            height: 20,
                            width: 20,
                            child: FCircularProgress(),
                          )
                        : const Text('Clear Artwork Cache'),
                  ),
                ),
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: FButton(
                    key: const Key('cache_clear_lyrics_btn'),
                    variant: FButtonVariant.outline,
                    onPress: _loading ? null : _clearLyricsCache,
                    child: _loading
                        ? const SizedBox(
                            height: 20,
                            width: 20,
                            child: FCircularProgress(),
                          )
                        : const Text('Clear Lyrics Cache'),
                  ),
                ),
              ],
            ),
          ),
        ] else if (!_loading) ...[
          // No stats available (no callbacks wired)
          Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  FLucideIcons.database,
                  size: 48,
                  color: colors.mutedForeground,
                ),
                const SizedBox(height: 12),
                Text(
                  'Storage analysis unavailable',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: colors.mutedForeground,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Cache analysis callbacks are not configured.',
                  style: TextStyle(
                    fontSize: 12,
                    color: colors.mutedForeground,
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

/// A single stat row with label and value.
class _StatRow extends StatelessWidget {
  const _StatRow({
    required this.label,
    required this.value,
    required this.color,
    this.isBold = false,
  });

  final String label;
  final String value;
  final Color color;
  final bool isBold;

  @override
  Widget build(BuildContext context) {
    final colors = context.theme.colors;
    return Row(
      children: [
        Expanded(
          child: Text(
            label,
            style: TextStyle(
              fontSize: 13,
              color: colors.mutedForeground,
              fontWeight: isBold ? FontWeight.w700 : FontWeight.w500,
            ),
          ),
        ),
        const SizedBox(width: 12),
        Text(
          value,
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w800,
            color: color,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ],
    );
  }
}
