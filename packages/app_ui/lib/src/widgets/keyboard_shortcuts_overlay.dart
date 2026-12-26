import 'package:app_ui/src/widgets/glass_surface.dart';
import 'package:flutter/widgets.dart';
import 'package:forui/forui.dart';

/// Keyboard shortcuts help overlay.
///
/// Lists every global hotkey handled by [AdaptiveShell] so desktop users can
/// discover and remember them. Matches Metrolist's `ShortcutsOverlay.kt` in
/// spirit: grouped, scannable, and dismissible with Escape.
class KeyboardShortcutsOverlay extends StatelessWidget {
  const KeyboardShortcutsOverlay({super.key});

  /// Show the shortcuts help as a bottom sheet.
  static Future<void> show(BuildContext context) {
    return showFSheet<void>(
      context: context,
      side: FLayout.btt,
      mainAxisMaxRatio: 0.82,
      builder: (_) => const KeyboardShortcutsOverlay(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.theme.colors;
    return GlassSurface(
      key: const Key('keyboard_shortcuts_sheet'),
      borderRadius: BorderRadius.circular(20),
      opacity: 0.92,
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Icon(
                FLucideIcons.keyboard,
                size: 20,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Keyboard shortcuts',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        color: colors.foreground,
                      ),
                    ),
                    Text(
                      'Press Escape or tap outside to close.',
                      style: TextStyle(
                        fontSize: 12,
                        color: colors.mutedForeground,
                      ),
                    ),
                  ],
                ),
              ),
              const Spacer(),
              FButton(
                key: const Key('shortcuts_close_btn'),
                variant: FButtonVariant.ghost,
                size: FButtonSizeVariant.xs,
                onPress: () => Navigator.pop(context),
                child: const Text('Close'),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Expanded(
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  ..._groups.map((g) => _shortcutGroup(context, g)),
                  const SizedBox(height: 16),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _shortcutGroup(BuildContext context, ShortcutGroup group) {
    final colors = context.theme.colors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          group.title,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w800,
            letterSpacing: 0.6,
            color: colors.mutedForeground,
          ),
        ),
        const SizedBox(height: 8),
        ...group.items.map(
          (item) => FTile(
            key: Key(
              'shortcut_${item.label.toLowerCase().replaceAll(' ', '_')}',
            ),
            prefix: SizedBox(
              width: 150,
              child: Text(
                item.keys,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12,
                  fontFeatures: const [FontFeature.tabularFigures()],
                  color: item.isAccent ? colors.primary : colors.foreground,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            title: Text(
              item.label,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
            subtitle: Text(
              item.desc,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11,
                color: colors.mutedForeground,
              ),
            ),
          ),
        ),
        const SizedBox(height: 14),
      ],
    );
  }
}

final class ShortcutGroup {
  const ShortcutGroup(this.title, this.items);
  final String title;
  final List<ShortcutItem> items;
}

final class ShortcutItem {
  const ShortcutItem(this.keys, this.label, this.desc, {this.isAccent = false});
  final String keys;
  final String label;
  final String desc;
  final bool isAccent;
}

final List<ShortcutGroup> _groups = [
  ShortcutGroup(
    'Playback',
    [
      ShortcutItem(
        'Space',
        'Play / Pause',
        'Toggles playback when no text field is focused.',
      ),
      ShortcutItem(
        'M',
        'Mute / Unmute',
        'Toggles the output mute state.',
      ),
      ShortcutItem(
        'Shift + ← / →',
        'Seek ±5 seconds',
        'Jumps backward or forward within the current track.',
      ),
      ShortcutItem(
        'Shift + ↑ / ↓',
        'Volume up / down',
        'Adjusts output volume in 5% steps.',
      ),
    ],
  ),
  ShortcutGroup(
    'Navigation',
    [
      ShortcutItem(
        'Ctrl + 1 / 2 / 3 / 4',
        'Switch tabs',
        'Jumps to Home / Library / Search / Settings.',
      ),
      ShortcutItem(
        'Alt + ← / →',
        'Back / Forward',
        'Navigates the shell history stack.',
      ),
      ShortcutItem(
        'Escape',
        'Close sub-view / back',
        'Closes albums, secondary views, or returns to the previous tab.',
      ),
    ],
  ),
  ShortcutGroup(
    'Shell & commands',
    [
      ShortcutItem(
        'Ctrl + K',
        'Command palette',
        'Opens search, radio, plugins, and folder management.',
        isAccent: true,
      ),
      ShortcutItem(
        'Ctrl + I',
        'Toggle inspector',
        'Shows/hides the lyrics + queue inspector panel (wide screens).',
      ),
      ShortcutItem(
        'F1',
        'Keyboard shortcuts',
        'Opens this help overlay.',
      ),
    ],
  ),
  ShortcutGroup(
    'Mouse',
    [
      ShortcutItem(
        'Back / Forward button',
        'Back / Forward',
        'Uses the mouse side buttons to navigate history.',
      ),
    ],
  ),
];
