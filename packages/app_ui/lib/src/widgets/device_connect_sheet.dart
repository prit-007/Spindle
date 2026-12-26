import 'package:app_ui/src/player_controller.dart';
import 'package:app_ui/src/widgets/glass_surface.dart';
import 'package:core_domain/core_domain.dart';
import 'package:flutter/widgets.dart';
import 'package:forui/forui.dart';

/// Device connect sheet.
///
/// Shows the active audio backend/driver and the currently selected output
/// device, and lets the user reset to the system default output. Full device
/// enumeration is owned by the audio engine backend
/// ([AudioEngine.setAudioOutputDevice]); this sheet is the UI surface that
/// drives it, matching Metrolist's `DeviceConnectSideSheet`.
class DeviceConnectSheet extends StatefulWidget {
  const DeviceConnectSheet({required this.controller, super.key});

  final PlayerController controller;

  /// Shows the device connect sheet as a bottom sheet.
  static Future<void> show(BuildContext context, PlayerController controller) {
    return showFSheet<void>(
      context: context,
      side: FLayout.btt,
      mainAxisMaxRatio: 0.6,
      builder: (_) => DeviceConnectSheet(controller: controller),
    );
  }

  @override
  State<DeviceConnectSheet> createState() => _DeviceConnectSheetState();
}

class _DeviceConnectSheetState extends State<DeviceConnectSheet> {
  Future<void> _resetToDefault() async {
    await widget.controller.setAudioOutputDevice(null);
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.theme.colors;
    final device = widget.controller.audioOutputDevice;
    return GlassSurface(
      key: const Key('device_connect_sheet'),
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
                'Audio Output Device',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  color: colors.foreground,
                ),
              ),
              const Spacer(),
              FButton(
                key: const Key('device_connect_close_btn'),
                variant: FButtonVariant.ghost,
                size: FButtonSizeVariant.xs,
                onPress: () => Navigator.pop(context),
                child: const Text('Close'),
              ),
            ],
          ),
          const SizedBox(height: 16),
          FTile(
            key: const Key('device_connect_backend_tile'),
            prefix: const Icon(FLucideIcons.memoryStick, size: 18),
            title: const Text('Audio backend'),
            subtitle: Text(
              widget.controller.audioBackendName,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          FTile(
            key: const Key('device_connect_driver_tile'),
            prefix: const Icon(FLucideIcons.slashSquare, size: 18),
            title: const Text('Audio driver'),
            subtitle: Text(
              widget.controller.audioDriverName,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          FTile(
            key: const Key('device_connect_device_tile'),
            prefix: Icon(
              device == null
                  ? FLucideIcons.speaker
                  : FLucideIcons.headphones,
              size: 18,
              color: device == null ? colors.mutedForeground : colors.primary,
            ),
            title: Text(
              device ?? 'System default',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            subtitle: Text(
              device == null
                  ? 'Using the system default output device.'
                  : 'Output routing to this device.',
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
            suffix: device != null
                ? FButton.icon(
                    key: const Key('device_connect_reset_btn'),
                    variant: FButtonVariant.ghost,
                    size: FButtonSizeVariant.xs,
                    onPress: _resetToDefault,
                    child: const Text('Reset'),
                  )
                : null,
          ),
          const SizedBox(height: 16),
          Text(
            'Changing the output device applies to the next track. Device '
            'enumeration is provided by the audio engine backend.',
            style: TextStyle(
              fontSize: 12,
              color: colors.mutedForeground,
            ),
          ),
          const SizedBox(height: 16),
        ],
      ),
    );
  }
}
