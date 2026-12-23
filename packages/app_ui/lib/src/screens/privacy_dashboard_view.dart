import 'package:flutter/widgets.dart';
import 'package:forui/forui.dart';

import 'package:app_ui/src/player_controller.dart';

/// Privacy Dashboard listing every active network-connected feature and what
/// data it sends, with a one-tap "Turn off all network features" action.
class PrivacyDashboardView extends StatelessWidget {
  const PrivacyDashboardView({required this.controller, super.key});

  final PlayerController controller;

  @override
  Widget build(BuildContext context) {
    final colors = context.theme.colors;
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final activePlugins = controller.plugins
            .where((p) => p.enabled)
            .toList();
        final activeItems = <({String key, String title, String sends})>[
          if (controller.onlineArtworkConsent)
            (
              key: 'privacy_item_artwork',
              title: 'Online Artwork Lookup',
              sends: 'Sends album & artist names to fetch cover posters.',
            ),
          if (controller.scrobblingEnabled)
            (
              key: 'privacy_item_scrobbling',
              title: 'Listening Scrobbler',
              sends: 'Sends played track title, artist, album, and timestamp.',
            ),
          if (controller.onlineLyricsConsent)
            (
              key: 'privacy_item_lyrics',
              title: 'Online Lyrics Lookup',
              sends:
                  'Sends track title, artist, album, and duration to LRCLIB.',
            ),
          for (final plugin in activePlugins)
            (
              key: 'privacy_item_plugin_${plugin.manifest.id}',
              title: 'Plugin: ${plugin.manifest.name}',
              sends: plugin.manifest.allowedDomains.isEmpty
                  ? 'Uses configured plugin endpoints.'
                  : 'Connects to: ${plugin.manifest.allowedDomains.join(', ')}',
            ),
        ];

        return FScaffold(
          header: FHeader.nested(
            title: const Text('Privacy Dashboard'),
            prefixes: [
              FHeaderAction.back(
                onPress: () => Navigator.of(context).maybePop(),
              ),
            ],
          ),
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              Text(
                'Review every active feature that makes network requests and what metadata it sends.',
                style: TextStyle(fontSize: 13, color: colors.mutedForeground),
              ),
              const SizedBox(height: 16),
              if (activeItems.isEmpty)
                FAlert(
                  key: const Key('privacy_all_offline_banner'),
                  icon: const Icon(FLucideIcons.shieldCheck),
                  title: const Text('All network features are off'),
                  subtitle: const Text(
                    'The app is running completely offline with local files only.',
                  ),
                )
              else ...[
                FTileGroup(
                  label: Text(
                    'Active Network Features (${activeItems.length})',
                  ),
                  children: [
                    for (final item in activeItems)
                      FTile(
                        key: Key(item.key),
                        prefix: const Icon(FLucideIcons.globe, size: 17),
                        title: Text(item.title),
                        subtitle: Text(item.sends),
                      ),
                  ],
                ),
                const SizedBox(height: 16),
                FButton(
                  key: const Key('privacy_turn_off_all_btn'),
                  variant: FButtonVariant.destructive,
                  prefix: const Icon(FLucideIcons.wifiOff, size: 16),
                  onPress: controller.disableAllNetworkFeatures,
                  child: const Text('Turn off all network features'),
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}
