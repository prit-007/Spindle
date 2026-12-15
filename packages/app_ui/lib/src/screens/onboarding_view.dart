import 'package:flutter/widgets.dart';
import 'package:forui/forui.dart';

/// Storage permission state during first-run onboarding.
enum StoragePermissionState { unknown, granted, denied, permanentlyDenied }

/// Three-step first-run onboarding flow:
/// 1. Welcome (local-first playback)
/// 2. Music folders & storage permission (with denial + skip handling)
/// 3. Start listening immediately while any scan continues in background
class OnboardingView extends StatefulWidget {
  const OnboardingView({
    required this.onComplete,
    this.onRequestStoragePermission,
    this.onPickFolder,
    this.onOpenSystemSettings,
    this.initialStep = 0,
    super.key,
  });

  final VoidCallback onComplete;
  final Future<StoragePermissionState> Function()? onRequestStoragePermission;
  final Future<String?> Function()? onPickFolder;
  final VoidCallback? onOpenSystemSettings;
  final int initialStep;

  @override
  State<OnboardingView> createState() => _OnboardingViewState();
}

class _OnboardingViewState extends State<OnboardingView> {
  late int _step = widget.initialStep.clamp(0, 2);
  StoragePermissionState _permissionState = StoragePermissionState.unknown;
  final List<String> _selectedFolders = <String>[];
  bool _busy = false;

  Future<void> _handlePickFolder() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      if (widget.onRequestStoragePermission != null &&
          _permissionState != StoragePermissionState.granted) {
        final result = await widget.onRequestStoragePermission!();
        if (!mounted) return;
        setState(() => _permissionState = result);
        if (result == StoragePermissionState.denied ||
            result == StoragePermissionState.permanentlyDenied) {
          return;
        }
      }
      if (widget.onPickFolder != null) {
        final picked = await widget.onPickFolder!();
        if (!mounted) return;
        if (picked != null &&
            picked.isNotEmpty &&
            !_selectedFolders.contains(picked)) {
          setState(() => _selectedFolders.add(picked));
        }
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.theme.colors;
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 460),
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: FCard(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Step ${_step + 1} of 3',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: colors.primary,
                    ),
                  ),
                  const SizedBox(height: 8),
                  if (_step == 0) ...[
                    const Text(
                      'Welcome to Music Player',
                      style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Private, local-first playback for your own audio library—no account required.',
                      style: TextStyle(
                        fontSize: 14,
                        color: colors.mutedForeground,
                      ),
                    ),
                    const SizedBox(height: 20),
                    FButton(
                      key: const Key('onboarding_continue_btn'),
                      onPress: () => setState(() => _step = 1),
                      child: const Text('Continue'),
                    ),
                  ] else if (_step == 1) ...[
                    const Text(
                      'Choose Music Folders',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Storage access lets the player read your local FLAC, MP3, and WAV files directly from your folders.',
                      style: TextStyle(
                        fontSize: 13,
                        color: colors.mutedForeground,
                      ),
                    ),
                    const SizedBox(height: 12),
                    if (_permissionState == StoragePermissionState.denied ||
                        _permissionState ==
                            StoragePermissionState.permanentlyDenied) ...[
                      FAlert(
                        key: const Key('onboarding_permission_denied_alert'),
                        variant: FAlertVariant.destructive,
                        icon: const Icon(FLucideIcons.shieldAlert),
                        title: Text(
                          _permissionState ==
                                  StoragePermissionState.permanentlyDenied
                              ? 'Storage permission was permanently denied.'
                              : 'Storage permission was denied.',
                        ),
                        subtitle: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Grant storage access in system settings to scan local music folders.',
                            ),
                            if (widget.onOpenSystemSettings != null) ...[
                              const SizedBox(height: 8),
                              FButton(
                                key: const Key('onboarding_open_settings_btn'),
                                size: FButtonSizeVariant.xs,
                                variant: FButtonVariant.outline,
                                mainAxisSize: MainAxisSize.min,
                                onPress: widget.onOpenSystemSettings,
                                child: const Text('Open System Settings'),
                              ),
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),
                    ],
                    if (_selectedFolders.isNotEmpty) ...[
                      for (final folder in _selectedFolders)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 4),
                          child: Text(
                            '• $folder',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12,
                              color: colors.foreground,
                            ),
                          ),
                        ),
                      const SizedBox(height: 8),
                    ],
                    FButton(
                      key: const Key('onboarding_pick_folder_btn'),
                      prefix: const Icon(FLucideIcons.folderPlus, size: 16),
                      onPress: _busy ? null : _handlePickFolder,
                      child: const Text('Pick Music Folder'),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: FButton(
                            key: const Key('onboarding_skip_btn'),
                            variant: FButtonVariant.ghost,
                            onPress: () => setState(() => _step = 2),
                            child: const Text('Skip for now'),
                          ),
                        ),
                        if (_selectedFolders.isNotEmpty) ...[
                          const SizedBox(width: 8),
                          Expanded(
                            child: FButton(
                              key: const Key('onboarding_next_btn'),
                              onPress: () => setState(() => _step = 2),
                              child: const Text('Next'),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ] else ...[
                    const Text(
                      'Ready to Listen',
                      style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Your library scans in the background so you can start playing immediately.',
                      style: TextStyle(
                        fontSize: 14,
                        color: colors.mutedForeground,
                      ),
                    ),
                    const SizedBox(height: 20),
                    FButton(
                      key: const Key('onboarding_finish_btn'),
                      onPress: widget.onComplete,
                      child: const Text('Start Listening'),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
