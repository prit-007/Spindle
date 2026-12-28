import 'package:core_domain/core_domain.dart';
import 'package:flutter/widgets.dart';
import 'package:forui/forui.dart';
import 'package:share_plus/share_plus.dart' show ShareParams, SharePlus, XFile;

import 'package:app_ui/src/player_controller.dart';
import 'package:app_ui/src/widgets/glass_surface.dart';
import 'package:app_ui/src/widgets/stat_chip.dart';

/// Backup & Restore screen — exports and imports the entire app database
/// as a portable JSON archive (`.mplaybackup`).
///
/// Uses callback functions provided by the composition root to perform
/// the actual file I/O, keeping `app_ui` independent of `core_data`.
class BackupRestoreView extends StatefulWidget {
  const BackupRestoreView({required this.controller, super.key});

  final PlayerController controller;

  @override
  State<BackupRestoreView> createState() => _BackupRestoreViewState();
}

class _BackupRestoreViewState extends State<BackupRestoreView> {
  ListeningStats? _stats;
  bool _loading = false;
  String? _statsError;
  String? _statusMessage;
  String? _lastExportedPath;
  bool _isSuccess = false;
  final TextEditingController _pathController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _loadStats();
  }

  @override
  void dispose() {
    _pathController.dispose();
    super.dispose();
  }

  Future<void> _loadStats() async {
    if (!mounted) return;
    setState(() => _loading = true);
    try {
      final stats = await widget.controller.getListeningStats();
      if (mounted) {
        setState(() {
          _stats = stats;
          _statsError = null;
        });
      }
    } catch (error) {
      widget.controller.logger.warning(
        'Backup: failed to load listening stats: $error',
      );
      if (mounted) {
        setState(() {
          _stats = null;
          _statsError = 'Could not load listening stats: $error';
        });
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _exportBackup() async {
    if (widget.controller.onBackupExport == null) return;
    setState(() {
      _loading = true;
      _statusMessage = null;
    });
    try {
      final result = await widget.controller.onBackupExport!();
      if (result.success && result.filePath != null) {
        await _shareBackupPath(result.filePath!);
      }
      if (mounted) {
        setState(() {
          _loading = false;
          _lastExportedPath = result.success ? result.filePath : null;
          _statusMessage = result.error ?? 'Backup exported successfully';
          _isSuccess = result.success;
          if (result.success) {
            _loadStats();
          }
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _loading = false;
          _statusMessage = 'Export failed: $e';
          _isSuccess = false;
        });
      }
    }
  }

  Future<void> _shareBackupPath(String path) async {
    if (widget.controller.onShareBackupFile != null) {
      await widget.controller.onShareBackupFile!(path);
      return;
    }
    await SharePlus.instance.share(
      ShareParams(
        files: [XFile(path)],
        subject: 'Music Player Backup (.mplaybackup)',
      ),
    );
  }

  Future<void> _pickBackupFile() async {
    final picker = widget.controller.onPickBackupFile;
    if (picker == null) return;
    try {
      final picked = await picker();
      if (picked != null && picked.trim().isNotEmpty && mounted) {
        setState(() {
          _pathController.text = picked.trim();
          _statusMessage = null;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _statusMessage = 'Could not pick file: $e';
          _isSuccess = false;
        });
      }
    }
  }

  Future<void> _importBackup() async {
    if (widget.controller.onBackupImport == null) return;
    final path = _pathController.text.trim();
    if (path.isEmpty) {
      setState(() {
        _statusMessage = 'Please enter a file path';
        _isSuccess = false;
      });
      return;
    }
    final confirmed = await showFDialog<bool>(
      context: context,
      builder: (dialogCtx, style, animation) => FDialog(
        animation: animation,
        builder: (ctx, dialogStyle) => Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Import backup?', style: dialogStyle.titleTextStyle),
              const SizedBox(height: 8),
              Text(
                'Importing a backup overwrites your current library, playlists, and settings.',
                style: dialogStyle.bodyTextStyle,
              ),
              const SizedBox(height: 16),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  FButton(
                    variant: FButtonVariant.outline,
                    mainAxisSize: MainAxisSize.min,
                    onPress: () => Navigator.of(dialogCtx).pop(false),
                    child: const Text('Cancel'),
                  ),
                  const SizedBox(width: 8),
                  FButton(
                    key: const Key('confirm_dialog_proceed_btn'),
                    variant: FButtonVariant.destructive,
                    mainAxisSize: MainAxisSize.min,
                    onPress: () => Navigator.of(dialogCtx).pop(true),
                    child: const Text('Overwrite & Import'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() {
      _loading = true;
      _statusMessage = null;
    });
    try {
      final result = await widget.controller.onBackupImport!(path);
      if (result.success) {
        await widget.controller.reloadArchiveAndHistory();
      }
      if (mounted) {
        setState(() {
          _loading = false;
          _statusMessage = result.error ?? 'Backup imported successfully';
          _isSuccess = result.success;
          if (result.success) {
            _loadStats();
          }
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _loading = false;
          _statusMessage = 'Import failed: $e';
          _isSuccess = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.theme.colors;

    return FScaffold(
      header: FHeader.nested(
        title: const Text('Backup & Restore'),
        prefixes: [
          FHeaderAction.back(onPress: () => Navigator.of(context).maybePop()),
        ],
      ),
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            'Export and import your entire library, settings, and listening history.',
            style: TextStyle(fontSize: 14, color: colors.mutedForeground),
          ),
          const SizedBox(height: 24),

          // Stats section
          if (_loading) ...[
            const Center(
              child: Padding(
                padding: EdgeInsets.all(48),
                child: FCircularProgress(),
              ),
            ),
          ] else ...[
            Text(
              'Current Library',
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
                  Row(
                    children: [
                      Expanded(
                        child: StatChip(
                          label: 'Tracks',
                          value: _stats?.uniqueTracks.toString() ?? '-',
                          icon: FLucideIcons.music,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: StatChip(
                          label: 'Total Plays',
                          value: _stats?.totalPlays.toString() ?? '-',
                          icon: FLucideIcons.playCircle,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: StatChip(
                          label: 'Artists',
                          value: _stats?.uniqueArtists.toString() ?? '-',
                          icon: FLucideIcons.users,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: StatChip(
                          label: 'First Play',
                          value: _stats?.firstPlayAt != null
                              ? _formatDate(_stats!.firstPlayAt!)
                              : '-',
                          icon: FLucideIcons.clock,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: StatChip(
                          label: 'Last Play',
                          value: _stats?.lastPlayAt != null
                              ? _formatDate(_stats!.lastPlayAt!)
                              : '-',
                          icon: FLucideIcons.clock,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            if (_statsError != null) ...[
              const SizedBox(height: 8),
              Text(
                _statsError!,
                key: const Key('backup_stats_error'),
                style: TextStyle(fontSize: 12, color: colors.destructive),
              ),
            ],
            const SizedBox(height: 24),
          ],

          // Backup actions
          GlassSurface(
            borderRadius: BorderRadius.circular(20),
            opacity: 0.72,
            padding: const EdgeInsets.all(24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Backup & Restore',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: colors.foreground,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Includes Library, Playlists, Smart Playlists, EQ/DSP Presets, '
                  'App Settings & Theme, Installed Plugins & Repos, and History.',
                  style: TextStyle(
                    fontSize: 12,
                    height: 1.4,
                    color: colors.mutedForeground,
                  ),
                ),
                const SizedBox(height: 16),
                if (_statusMessage != null) ...[
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: (_isSuccess ? colors.primary : colors.destructive)
                          .withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color:
                            (_isSuccess ? colors.primary : colors.destructive)
                                .withValues(alpha: 0.3),
                      ),
                    ),
                    child: Text(
                      _statusMessage!,
                      style: TextStyle(
                        fontSize: 13,
                        color:
                            (_isSuccess ? colors.primary : colors.destructive)
                                .withValues(alpha: 0.8),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                ],
                SizedBox(
                  width: double.infinity,
                  child: FButton(
                    key: const Key('backup_export_btn'),
                    variant: FButtonVariant.primary,
                    onPress: _loading ? null : _exportBackup,
                    child: _loading
                        ? const FCircularProgress(
                            size: FCircularProgressSizeVariant.xs,
                          )
                        : const Text('Export Backup'),
                  ),
                ),
                if (_lastExportedPath != null) ...[
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    child: FButton(
                      key: const Key('backup_share_btn'),
                      variant: FButtonVariant.secondary,
                      prefix: const Icon(FLucideIcons.share2, size: 15),
                      onPress: _loading
                          ? null
                          : () => _shareBackupPath(_lastExportedPath!),
                      child: const Text('Share / Save Backup (.mplaybackup)'),
                    ),
                  ),
                ],
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: FButton(
                    key: const Key('backup_import_btn'),
                    variant: FButtonVariant.outline,
                    onPress: _loading ? null : _importBackup,
                    child: const Text('Import Backup'),
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Import File Path',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: colors.mutedForeground,
                      ),
                    ),
                    if (widget.controller.onPickBackupFile != null)
                      FButton(
                        key: const Key('backup_pick_file_btn'),
                        variant: FButtonVariant.outline,
                        mainAxisSize: MainAxisSize.min,
                        prefix: const Icon(FLucideIcons.folderOpen, size: 14),
                        onPress: _loading ? null : _pickBackupFile,
                        child: const Text('Choose File'),
                      ),
                  ],
                ),
                const SizedBox(height: 8),
                FTextField(
                  control: FTextFieldControl.managed(
                    controller: _pathController,
                  ),
                  hint: '/path/to/backup.mplaybackup',
                  label: const Text('File Path'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  String _formatDate(DateTime date) {
    return '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
  }
}
