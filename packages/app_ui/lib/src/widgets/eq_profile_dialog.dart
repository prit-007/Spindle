import 'package:app_ui/src/player_controller.dart';
import 'package:app_ui/src/widgets/glass_surface.dart';
import 'package:core_domain/core_domain.dart';
import 'package:flutter/widgets.dart';
import 'package:forui/forui.dart';

/// Bottom-sheet dialog to save, load, rename, and delete EQ profiles.
///
/// Parity with Metrolist's `MetroEqProfilePicker` profile management flow:
/// users can save the current DSP profile under a name, activate a saved
/// profile, rename it, or delete it.
class EqProfileDialog extends StatefulWidget {
  const EqProfileDialog({required this.controller, super.key});

  final PlayerController controller;

  /// Shows the profile picker as a bottom sheet and returns the id of the
  /// profile the user chose to activate, or null if they cancelled.
  static Future<String?> show(BuildContext context, PlayerController controller) {
    return showFSheet<String?>(
      context: context,
      side: FLayout.btt,
      mainAxisMaxRatio: 0.82,
      builder: (_) => EqProfileDialog(controller: controller),
    );
  }

  @override
  State<EqProfileDialog> createState() => _EqProfileDialogState();
}

class _EqProfileDialogState extends State<EqProfileDialog> {
  final TextEditingController _nameController = TextEditingController();
  String? _renamingId;
  String _renameBuffer = '';

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  Future<void> _saveCurrent() async {
    final name = _nameController.text.trim();
    if (name.isEmpty) return;
    await widget.controller.saveEqProfile(name);
    if (!mounted) return;
    _nameController.clear();
    setState(() {});
  }

  EqProfileEntry? _findProfile(String id) {
    for (final e in widget.controller.eqProfiles) {
      if (e.id == id) return e;
    }
    return null;
  }

  String? _findProfileId(DspProfile profile) {
    for (final e in widget.controller.eqProfiles) {
      if (e.profile == profile) return e.id;
    }
    return null;
  }

  Future<void> _delete(String id) async {
    final entry = _findProfile(id);
    if (entry == null) return;
    final confirmed = await showFDialog<bool>(
      context: context,
      builder: (context, style, animation) => GlassSurface(
        key: const Key('eq_profile_delete_confirm'),
        borderRadius: BorderRadius.circular(16),
        opacity: 0.92,
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Delete profile',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                color: context.theme.colors.foreground,
              ),
            ),
            const SizedBox(height: 12),
            Text(
              'Delete “${entry.name}”? This cannot be undone.',
              style: TextStyle(color: context.theme.colors.foreground),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: FButton(
                    variant: FButtonVariant.ghost,
                    onPress: () => Navigator.pop(context, false),
                    child: const Text('Cancel'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: FButton(
                    onPress: () => Navigator.pop(context, true),
                    child: const Text('Delete'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
    if (confirmed == true && mounted) {
      await widget.controller.deleteEqProfile(id);
      if (mounted) setState(() {});
    }
  }

  void _startRename(EqProfileEntry entry) {
    setState(() {
      _renamingId = entry.id;
      _renameBuffer = entry.name;
    });
  }

  Future<void> _finishRename(String id) async {
    final buffer = _renameBuffer.trim();
    if (buffer.isEmpty && mounted) {
      setState(() => _renamingId = null);
      return;
    }
    await widget.controller.renameEqProfile(id, buffer);
    if (mounted) setState(() => _renamingId = null);
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.theme.colors;
    final profiles = widget.controller.eqProfiles;
    final activeProfile = widget.controller.dspProfile;
    final activeId = _findProfileId(activeProfile);

    return GlassSurface(
      key: const Key('eq_profile_sheet'),
      borderRadius: BorderRadius.circular(20),
      opacity: 0.92,
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Text(
                'EQ Profiles',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  color: colors.foreground,
                ),
              ),
              const Spacer(),
              FButton(
                key: const Key('eq_profile_close_btn'),
                variant: FButtonVariant.ghost,
                size: FButtonSizeVariant.xs,
                onPress: () => Navigator.pop(context),
                child: const Text('Close'),
              ),
            ],
          ),
          const SizedBox(height: 16),
          // Save the current profile.
          GlassSurface(
            key: const Key('eq_profile_save_card'),
            borderRadius: BorderRadius.circular(14),
            opacity: 0.6,
            padding: const EdgeInsets.all(14),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: FTextField(
                        key: const Key('eq_profile_name_field'),
                        control: FTextFieldControl.managed(
                          controller: _nameController,
                        ),
                        hint: 'Profile name',
                      ),
                    ),
                    const SizedBox(width: 8),
                    FButton(
                      key: const Key('eq_profile_save_btn'),
                      variant: FButtonVariant.primary,
                      size: FButtonSizeVariant.sm,
                      onPress: _saveCurrent,
                      child: const Text('Save'),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  'Save the current equalizer + preamp settings as a named '
                  'profile you can recall later.',
                  style: TextStyle(
                    fontSize: 11,
                    color: colors.mutedForeground,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          // Saved profiles list.
          Text(
            'Saved profiles',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.6,
              color: colors.mutedForeground,
            ),
          ),
          const SizedBox(height: 8),
          if (profiles.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              child: Center(
                child: Text(
                  'No saved profiles yet.',
                  style: TextStyle(color: colors.mutedForeground),
                ),
              ),
            ),
          ...profiles.map((entry) {
            final isRenaming = _renamingId == entry.id;
            return RepaintBoundary(
              child: FTile(
                key: Key('eq_profile_${entry.id}'),
                selected: entry.id == activeId,
                title: isRenaming
                    ? FTextField(
                        key: Key('eq_profile_rename_${entry.id}'),
                        control: FTextFieldControl.managed(
                          controller: TextEditingController(
                            text: _renameBuffer,
                          ),
                        ),
                        autofocus: true,
                      )
                    : Text(
                        entry.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                subtitle: Text(
                  '${entry.profile.eqBands.length} bands',
                  style: TextStyle(
                    fontSize: 11,
                    color: colors.mutedForeground,
                  ),
                ),
                suffix: isRenaming
                    ? Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          FButton.icon(
                            key: Key('eq_profile_rename_done_${entry.id}'),
                            variant: FButtonVariant.ghost,
                            size: FButtonSizeVariant.xs,
                            onPress: () => _finishRename(entry.id),
                            child: const Icon(FLucideIcons.check, size: 14),
                          ),
                          const SizedBox(width: 6),
                          FButton.icon(
                            key: Key('eq_profile_rename_cancel_${entry.id}'),
                            variant: FButtonVariant.ghost,
                            size: FButtonSizeVariant.xs,
                            onPress: () {
                              setState(() => _renamingId = null);
                            },
                            child: const Icon(FLucideIcons.x, size: 14),
                          ),
                        ],
                      )
                    : Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          FButton.icon(
                            key: Key('eq_profile_load_${entry.id}'),
                            variant: FButtonVariant.ghost,
                            size: FButtonSizeVariant.xs,
                            onPress: () {
                              widget.controller.loadEqProfile(entry.id);
                              Navigator.pop(context, entry.id);
                            },
                            child: const Icon(FLucideIcons.play, size: 14),
                          ),
                          const SizedBox(width: 6),
                          FButton.icon(
                            key: Key('eq_profile_rename_btn_${entry.id}'),
                            variant: FButtonVariant.ghost,
                            size: FButtonSizeVariant.xs,
                            onPress: () => _startRename(entry),
                            child: const Icon(FLucideIcons.edit, size: 14),
                          ),
                          const SizedBox(width: 6),
                          FButton.icon(
                            key: Key('eq_profile_delete_${entry.id}'),
                            variant: FButtonVariant.ghost,
                            size: FButtonSizeVariant.xs,
                            onPress: () => _delete(entry.id),
                            child: const Icon(FLucideIcons.trash2, size: 14),
                          ),
                        ],
                      ),
                onPress: () {
                  if (isRenaming) return;
                  widget.controller.loadEqProfile(entry.id);
                  Navigator.pop(context, entry.id);
                },
              ),
            );
          }),
          const SizedBox(height: 16),
        ],
      ),
    );
  }
}
