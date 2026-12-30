import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:forui/forui.dart';

import 'package:app_ui/src/player_controller.dart';
import 'package:app_ui/src/screens/settings_subpages.dart';
import 'package:app_ui/src/widgets/studio_page_route.dart';

/// App metadata, open-source licenses (including libmpv LGPL-3.0+),
/// diagnostics export, and the Activity Logs entry point.
class AboutView extends StatelessWidget {
  const AboutView({
    required this.controller,
    this.appVersion = '1.6.1',
    super.key,
  });

  final PlayerController controller;
  final String appVersion;

  Future<void> _exportDiagnostics(BuildContext context) async {
    final buffer = StringBuffer()
      ..writeln('Music Player Diagnostics')
      ..writeln('Version: $appVersion')
      ..writeln('Tracks: ${controller.libraryTracks.length}')
      ..writeln('Active plugins: ${controller.activePluginCount}')
      ..writeln('Recent logs: ${controller.logger.history.length}');
    if (controller.logger.pluginHealthSummaryProvider != null) {
      buffer.writeln(
        'Plugin health: ${controller.logger.pluginHealthSummaryProvider!()}',
      );
    }
    await Clipboard.setData(ClipboardData(text: buffer.toString()));
    controller.logger.info('Diagnostics: exported summary to clipboard');
    if (context.mounted) {
      showFToast(
        context: context,
        title: const Text('Diagnostics copied'),
        description: const Text(
          'Redacted diagnostic summary copied to clipboard.',
        ),
      );
    }
  }

  void _showLicensesDialog(BuildContext context) {
    unawaited(
      showFDialog<void>(
        context: context,
        builder: (dialogContext, style, animation) => Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 440),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: FCard(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Text(
                      'Open-Source Licenses',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Audio playback is powered by dynamically linked libmpv '
                      '(LGPL-3.0+), FFmpeg, SQLite FTS5, and Flutter/Rust '
                      'open-source packages. Editorial typography bundles '
                      'Playfair Display, Cormorant Garamond, and Montserrat '
                      'under SIL OFL 1.1 (assets/fonts/licenses/).',
                    ),
                    const SizedBox(height: 16),
                    FButton(
                      onPress: () => Navigator.of(dialogContext).pop(),
                      child: const Text('Close'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.theme.colors;
    return FScaffold(
      header: FHeader.nested(
        title: const Text('About'),
        prefixes: [
          FHeaderAction.back(onPress: () => Navigator.of(context).pop()),
        ],
      ),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
        children: [
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 720),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  FTileGroup(
                    label: const Text('Application'),
                    children: [
                      FTile(
                        prefix: const Icon(FLucideIcons.info, size: 17),
                        title: const Text('Version'),
                        subtitle: Text(appVersion),
                      ),
                      FTile(
                        prefix: const Icon(FLucideIcons.scale, size: 17),
                        title: const Text('Licenses'),
                        subtitle: const Text(
                          'Dynamically linked libmpv (LGPL-3.0+) & open-source notices',
                        ),
                        suffix: const Icon(FLucideIcons.chevronRight, size: 16),
                        onPress: () => _showLicensesDialog(context),
                      ),
                      FTile(
                        key: const Key('about_updates_tile'),
                        prefix: const Icon(FLucideIcons.download, size: 17),
                        title: const Text('App Updates'),
                        subtitle: Text(
                          controller.availableUpdate != null
                              ? 'Update available: ${controller.availableUpdate!.tagName}'
                              : 'Check for new releases',
                        ),
                        suffix: const Icon(FLucideIcons.chevronRight, size: 16),
                        onPress: () => Navigator.of(context).push(
                          StudioPageRoute<void>(
                            origin: StudioPageRoute.originFromContext(context),
                            builder: (_) =>
                                UpdatesSettingsPage(controller: controller),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  FTileGroup(
                    label: const Text('Diagnostics & Logs'),
                    children: [
                      FTile(
                        key: const Key('about_export_diagnostics'),
                        prefix: const Icon(FLucideIcons.download, size: 17),
                        title: const Text('Export Diagnostics'),
                        subtitle: Text(
                          'Copy a redacted diagnostic summary to clipboard',
                          style: TextStyle(color: colors.mutedForeground),
                        ),
                        onPress: () => unawaited(_exportDiagnostics(context)),
                      ),
                      FTile(
                        key: const Key('about_view_logs'),
                        prefix: const Icon(FLucideIcons.fileText, size: 17),
                        title: const Text('View logs'),
                        subtitle: const Text(
                          'Inspect app activity, errors, and export logs',
                        ),
                        suffix: const Icon(FLucideIcons.chevronRight, size: 16),
                        onPress: () {
                          controller.logger.info(
                            'Navigation: opened Activity Logs',
                          );
                          Navigator.of(
                            context,
                            rootNavigator: true,
                          ).pushNamed('/logs');
                        },
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
