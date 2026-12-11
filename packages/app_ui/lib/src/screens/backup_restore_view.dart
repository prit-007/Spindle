import 'package:core_domain/core_domain.dart';
import 'package:flutter/widgets.dart';
import 'package:forui/forui.dart';

import 'package:app_ui/src/player_controller.dart';
import 'package:app_ui/src/widgets/glass_surface.dart';

/// Backup & Restore screen — exports and imports the entire app database
/// as a portable JSON archive (`.mplaybackup`).
///
/// Uses callback functions provided by the composition root to perform
/// the actual file I/O, keeping `app_ui` independent of `core_data`.
class BackupRestoreView extends StatefulWidget {
  const BackupRestoreView({
    required this.controller,
    super.key,
  });

  final PlayerController controller;

  @override
  State<BackupRestoreView> createState() => _BackupRestoreViewState();
}

class _BackupRestoreViewState extends State<BackupRestoreView> {
  ListeningStats? _stats;
  bool _loading = false;
  String? _statusMessage;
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
      if (mounted) setState(() => _stats = stats);
    } catch (_) {
      if (mounted) setState(() => _stats = null);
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
      if (mounted) {
        setState(() {
          _loading = false;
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
    setState(() {
      _loading = true;
      _statusMessage = null;
    });
    try {
      final result = await widget.controller.onBackupImport!(path);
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

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        // Header
        Text(
          'Backup & Restore',
          style: TextStyle(
            fontSize: 24,
            fontWeight: FontWeight.w800,
            color: colors.foreground,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          'Export and import your entire library, settings, and listening history.',
          style: TextStyle(
            fontSize: 14,
            color: colors.mutedForeground,
          ),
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
                      child: _StatChip(
                        label: 'Tracks',
                        value: _stats?.uniqueTracks.toString() ?? '-',
                        icon: FLucideIcons.music,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _StatChip(
                        label: 'Total Plays',
                        value: _stats?.totalPlays.toString() ?? '-',
                        icon: FLucideIcons.playCircle,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _StatChip(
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
                      child: _StatChip(
                        label: 'First Play',
                        value: _stats?.firstPlayAt != null
                            ? _formatDate(_stats!.firstPlayAt!)
                            : '-',
                        icon: FLucideIcons.clock,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _StatChip(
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
                  key: const Key('backup_export_btn'),
                  variant: FButtonVariant.primary,
                  onPress: _loading ? null : _exportBackup,
                  child: _loading
                      ? const FCircularProgress(size: FCircularProgressSizeVariant.xs)
                      : const Text('Export Backup'),
                ),
              ),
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
              Text(
                'Import File Path',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: colors.mutedForeground,
                ),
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
    );
  }

  String _formatDate(DateTime date) {
    return '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
  }
}

/// Small stat chip for the backup view.
class _StatChip extends StatelessWidget {
  const _StatChip({
    required this.label,
    required this.value,
    required this.icon,
  });

  final String label;
  final String value;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final colors = context.theme.colors;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: colors.background.withValues(alpha: 0.3),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: colors.border.withValues(alpha: 0.3),
        ),
      ),
      child: Column(
        children: [
          Icon(icon, color: colors.primary, size: 20),
          const SizedBox(height: 8),
          Text(
            value,
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w700,
              color: colors.foreground,
            ),
          ),
          Text(
            label,
            style: TextStyle(
              fontSize: 11,
              color: colors.mutedForeground,
            ),
          ),
        ],
      ),
    );
  }
}
