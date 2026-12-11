import 'package:app_ui/src/player_controller.dart';
import 'package:app_ui/src/widgets/glass_surface.dart';
import 'package:core_domain/core_domain.dart';
import 'package:flutter/widgets.dart';
import 'package:forui/forui.dart';

/// Lyrics provider picker dialog.
///
/// Shows all configured lyrics providers with priority ordering, enable/disable
/// toggles, and up/down controls for reordering. Changes are applied immediately
/// as the user interacts (no separate save/cancel).
class LyricsProviderPicker extends StatelessWidget {
  const LyricsProviderPicker({
    required this.controller,
    super.key,
  });

  final PlayerController controller;

  /// Shows the lyrics provider picker as a bottom sheet.
  static Future<void> show({
    required BuildContext context,
    required PlayerController controller,
  }) {
    return showFSheet<void>(
      context: context,
      side: FLayout.btt,
      mainAxisMaxRatio: 0.82,
      builder: (ctx) => LyricsProviderPicker(controller: controller),
    );
  }

  @override
  Widget build(BuildContext context) {
    final providers = controller.lyricsProviders;
    final colors = context.theme.colors;

    return GlassSurface(
      key: const Key('lyrics_provider_picker'),
      borderRadius: BorderRadius.circular(20),
      opacity: 0.9,
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Text(
                'Lyrics Providers',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  color: colors.foreground,
                ),
              ),
              const Spacer(),
              FButton(
                key: const Key('lyrics_provider_close_btn'),
                variant: FButtonVariant.ghost,
                size: FButtonSizeVariant.xs,
                onPress: () => Navigator.pop(context),
                child: const Text('Close'),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            'Providers are tried in order. The first one with matching lyrics wins.',
            style: TextStyle(
              fontSize: 13,
              color: colors.mutedForeground,
            ),
          ),
          const SizedBox(height: 16),
          ...providers.asMap().entries.map((entry) {
            final i = entry.key;
            final p = entry.value;
            return _ProviderRow(
              key: Key('lyrics_provider_${p.name}'),
              provider: p,
              index: i,
              onToggle: () => controller.toggleLyricsProviderEnabled(p.name),
              onMoveUp: i > 0
                  ? () => controller.setLyricsProviderPriority(p.name, i - 1)
                  : null,
              onMoveDown: i < providers.length - 1
                  ? () => controller.setLyricsProviderPriority(p.name, i + 1)
                  : null,
            );
          }),
          const SizedBox(height: 16),
          FButton(
            key: const Key('lyrics_provider_clear_btn'),
            variant: FButtonVariant.outline,
            size: FButtonSizeVariant.md,
            onPress: () {
              controller.setLyricsProviderPriority('Cache', 0);
              controller.setLyricsProviderPriority('Embedded Tags', 1);
              controller.setLyricsProviderPriority('Sidecar Files', 2);
              controller.setLyricsProviderPriority('LRCLIB', 3);
              Navigator.pop(context);
            },
            child: const Text('Reset to Defaults'),
          ),
        ],
      ),
    );
  }
}

/// A single row in the lyrics provider picker.
class _ProviderRow extends StatelessWidget {
  const _ProviderRow({
    required this.provider,
    required this.index,
    required this.onToggle,
    this.onMoveUp,
    this.onMoveDown,
    super.key,
  });

  final LyricsProvider provider;
  final int index;
  final VoidCallback onToggle;
  final VoidCallback? onMoveUp;
  final VoidCallback? onMoveDown;

  @override
  Widget build(BuildContext context) {
    final colors = context.theme.colors;
    final enabled = provider.enabled;

    return FTile(
      key: Key('provider_row_${provider.name}'),
      title: Text(
        provider.name,
        style: TextStyle(
          fontWeight: FontWeight.w600,
          color: enabled ? colors.foreground : colors.mutedForeground,
        ),
      ),
      subtitle: Text(
        '${_label(provider.type)} · priority ${provider.priority + 1}',
        style: TextStyle(
          fontSize: 11,
          color: colors.mutedForeground,
        ),
      ),
      prefix: FSwitch(
        key: Key('provider_switch_${provider.name}'),
        value: enabled,
        onChange: (_) => onToggle(),
      ),
      suffix: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (onMoveUp != null)
            FButton.icon(
              key: Key('provider_move_up_${provider.name}'),
              variant: FButtonVariant.ghost,
              size: FButtonSizeVariant.xs,
              onPress: onMoveUp,
              child: const Icon(FLucideIcons.chevronUp, size: 14),
            ),
          if (onMoveDown != null)
            FButton.icon(
              key: Key('provider_move_down_${provider.name}'),
              variant: FButtonVariant.ghost,
              size: FButtonSizeVariant.xs,
              onPress: onMoveDown,
              child: const Icon(FLucideIcons.chevronDown, size: 14),
            ),
        ],
      ),
    );
  }

  String _label(LyricsProviderType type) {
    switch (type) {
      case LyricsProviderType.cache:
        return 'Cache';
      case LyricsProviderType.embedded:
        return 'Embedded tags';
      case LyricsProviderType.sidecar:
        return 'Sidecar file';
      case LyricsProviderType.online:
        return 'Online';
    }
  }
}
