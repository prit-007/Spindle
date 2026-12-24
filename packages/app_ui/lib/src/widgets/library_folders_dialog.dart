import 'dart:async';

import 'package:app_ui/src/player_controller.dart';
import 'package:flutter/widgets.dart';
import 'package:forui/forui.dart';

/// Desktop-friendly modal dialog to inspect, add, remove, and rescan local
/// music library folders.
class LibraryFoldersDialog extends StatefulWidget {
  const LibraryFoldersDialog({required this.controller, super.key});

  final PlayerController controller;

  static Future<void> show(
    BuildContext context, {
    required PlayerController controller,
  }) {
    return showFDialog<void>(
      context: context,
      builder: (_, _, _) => LibraryFoldersDialog(controller: controller),
    );
  }

  @override
  State<LibraryFoldersDialog> createState() => _LibraryFoldersDialogState();
}

class _LibraryFoldersDialogState extends State<LibraryFoldersDialog> {
  final TextEditingController _pathController = TextEditingController();
  bool _busy = false;
  String? _status;

  PlayerController get controller => widget.controller;

  @override
  void dispose() {
    _pathController.dispose();
    super.dispose();
  }

  Future<void> _addFolder() async {
    final path = _pathController.text.trim();
    if (path.isEmpty) return;
    setState(() {
      _busy = true;
      _status = null;
    });
    try {
      await controller.addLibraryFolder(path);
      _pathController.clear();
      if (mounted) {
        setState(() => _status = 'Added folder and refreshed scan list.');
      }
    } on Object catch (error) {
      if (mounted) {
        setState(() => _status = 'Could not add folder: $error');
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _browseFolder() async {
    setState(() {
      _busy = true;
      _status = null;
    });
    try {
      final picked = await controller.browseLibraryFolder();
      if (picked != null && picked.trim().isNotEmpty) {
        await controller.addLibraryFolder(picked.trim());
        if (mounted) {
          setState(() => _status = 'Added "$picked".');
        }
      }
    } on Object catch (error) {
      if (mounted) {
        setState(() => _status = 'Folder picker unavailable: $error');
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _removeFolder(String path) async {
    setState(() {
      _busy = true;
      _status = null;
    });
    try {
      await controller.removeLibraryFolder(path);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _rescan() async {
    setState(() {
      _busy = true;
      _status = 'Scanning configured folders…';
    });
    try {
      await controller.rescanLibrary();
      if (mounted) {
        setState(() => _status = 'Library scan complete.');
      }
    } on Object catch (error) {
      if (mounted) {
        setState(() => _status = 'Scan failed: $error');
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.theme.colors;
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final folders = controller.libraryFolders;
        return Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520, maxHeight: 540),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: colors.card,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: colors.border),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          const Icon(FLucideIcons.folderSearch, size: 18),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'Music Folders',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w800,
                                color: colors.foreground,
                              ),
                            ),
                          ),
                          FButton.icon(
                            variant: FButtonVariant.ghost,
                            size: FButtonSizeVariant.xs,
                            onPress: () => Navigator.of(context).pop(),
                            child: const Icon(FLucideIcons.x, size: 16),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Local folders scanned and watched for audio files on this device.',
                        style: TextStyle(
                          fontSize: 12,
                          color: colors.mutedForeground,
                        ),
                      ),
                      const SizedBox(height: 14),
                      Row(
                        children: [
                          Expanded(
                            child: FTextField(
                              key: const Key('library_folder_input'),
                              control: FTextFieldControl.managed(
                                controller: _pathController,
                              ),
                              hint: 'Enter folder path (e.g. ~/Music)',
                              onSubmit: (_) => unawaited(_addFolder()),
                            ),
                          ),
                          const SizedBox(width: 8),
                          FButton(
                            key: const Key('library_folder_add_btn'),
                            size: FButtonSizeVariant.sm,
                            mainAxisSize: MainAxisSize.min,
                            onPress: _busy
                                ? null
                                : () => unawaited(_addFolder()),
                            child: const Text('Add'),
                          ),
                          if (controller.canBrowseLibraryFolder) ...[
                            const SizedBox(width: 8),
                            FButton(
                              key: const Key('library_folder_browse_btn'),
                              size: FButtonSizeVariant.sm,
                              variant: FButtonVariant.outline,
                              mainAxisSize: MainAxisSize.min,
                              prefix: const Icon(
                                FLucideIcons.folderOpen,
                                size: 14,
                              ),
                              onPress: _busy
                                  ? null
                                  : () => unawaited(_browseFolder()),
                              child: const Text('Browse'),
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 12),
                      Flexible(
                        child: folders.isEmpty
                            ? Padding(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 16,
                                ),
                                child: Text(
                                  'No folders configured yet.',
                                  style: TextStyle(
                                    fontSize: 13,
                                    color: colors.mutedForeground,
                                  ),
                                ),
                              )
                            : ListView.separated(
                                shrinkWrap: true,
                                itemCount: folders.length,
                                separatorBuilder: (_, _) =>
                                    const SizedBox(height: 6),
                                itemBuilder: (context, index) {
                                  final folder = folders[index];
                                  return DecoratedBox(
                                    decoration: BoxDecoration(
                                      color: colors.secondary.withValues(
                                        alpha: 0.35,
                                      ),
                                      borderRadius: BorderRadius.circular(10),
                                      border: Border.all(color: colors.border),
                                    ),
                                    child: Padding(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 12,
                                        vertical: 8,
                                      ),
                                      child: Row(
                                        children: [
                                          Icon(
                                            FLucideIcons.folder,
                                            size: 15,
                                            color: colors.primary,
                                          ),
                                          const SizedBox(width: 10),
                                          Expanded(
                                            child: Text(
                                              folder,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: TextStyle(
                                                fontSize: 12,
                                                color: colors.foreground,
                                              ),
                                            ),
                                          ),
                                          FButton.icon(
                                            key: Key(
                                              'library_folder_remove_$index',
                                            ),
                                            variant: FButtonVariant.ghost,
                                            size: FButtonSizeVariant.xs,
                                            onPress: _busy
                                                ? null
                                                : () => unawaited(
                                                    _removeFolder(folder),
                                                  ),
                                            child: const Icon(
                                              FLucideIcons.trash2,
                                              size: 14,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  );
                                },
                              ),
                      ),
                      if (_status != null) ...[
                        const SizedBox(height: 10),
                        Text(
                          _status!,
                          style: TextStyle(
                            fontSize: 12,
                            color: colors.mutedForeground,
                          ),
                        ),
                      ],
                      const SizedBox(height: 14),
                      Row(
                        children: [
                          Expanded(
                            child: FButton(
                              key: const Key('library_folder_rescan_btn'),
                              size: FButtonSizeVariant.sm,
                              variant: FButtonVariant.primary,
                              prefix: const Icon(
                                FLucideIcons.refreshCw,
                                size: 14,
                              ),
                              onPress: _busy
                                  ? null
                                  : () => unawaited(_rescan()),
                              child: const Text('Rescan Now'),
                            ),
                          ),
                          const SizedBox(width: 10),
                          FButton(
                            size: FButtonSizeVariant.sm,
                            variant: FButtonVariant.outline,
                            mainAxisSize: MainAxisSize.min,
                            onPress: () => Navigator.of(context).pop(),
                            child: const Text('Done'),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
