import 'dart:async';

import 'package:core_domain/core_domain.dart';
import 'package:flutter/widgets.dart';
import 'package:forui/forui.dart';

import 'package:app_ui/src/player_controller.dart';
import 'package:app_ui/src/plugins/capability_labels.dart';
import 'package:app_ui/src/widgets/glass_surface.dart';
import 'package:app_ui/src/window_size_class.dart';
import 'package:app_ui/src/widgets/studio_skeleton.dart';

/// Dedicated Sources & Extensions hub with declarative plugin config drawers,
/// sandbox security allowlists, and draggable Smart Replace failover priority.
class PluginsView extends StatefulWidget {
  const PluginsView({required this.controller, super.key});

  final PlayerController controller;

  @override
  State<PluginsView> createState() => _PluginsViewState();
}

class _PluginsViewState extends State<PluginsView> {
  final TextEditingController _catalogQuery = TextEditingController();
  PluginCapability? _capabilityFilter;
  bool _isCheckingUpdates = false;
  int _activeSection = 0;
  String? _statusMessage;
  bool _statusIsError = false;
  List<({String pluginName, int latencyMs, double confidence})>? _matchResults;

  PlayerController get controller => widget.controller;

  @override
  void dispose() {
    _catalogQuery.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller.pluginsListenable,
      builder: (context, _) {
        final plugins = controller.plugins;
        final repos = controller.pluginRepositories;

        if (controller.isLibraryLoading && plugins.isEmpty) {
          return const PluginsPageSkeleton();
        }

        return LayoutBuilder(
          builder: (context, constraints) {
            final isCompactLandscape =
                consoleLayoutClassFor(MediaQuery.sizeOf(context)) ==
                ConsoleLayoutClass.compactLandscape;
            final showSidePanel =
                !isCompactLandscape && constraints.maxWidth >= 980;
            final mainWidth = showSidePanel
                ? constraints.maxWidth - 368.0
                : constraints.maxWidth - 32.0;
            final gridColumns = isCompactLandscape
                ? 1
                : mainWidth >= 1020
                ? 3
                : mainWidth >= 560
                ? 2
                : 1;
            return Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1600),
                child: showSidePanel
                    ? Padding(
                        padding: const EdgeInsets.fromLTRB(24, 16, 24, 0),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Expanded(
                              child: ListView(
                                padding: const EdgeInsets.only(bottom: 120),
                                children: [
                                  _header(
                                    context,
                                    controller.activePluginCount,
                                    repos.length,
                                  ),
                                  const SizedBox(height: 14),
                                  _sectionPills(
                                    context,
                                    includeFailover: false,
                                  ),
                                  const SizedBox(height: 8),
                                  if (_activeSection == 1)
                                    _discoverTab(
                                      context,
                                      embedded: true,
                                      gridColumns: gridColumns,
                                    )
                                  else
                                    _installedTab(
                                      context,
                                      embedded: true,
                                      gridColumns: gridColumns,
                                    ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 20),
                            SizedBox(
                              width: 320,
                              child: _failoverPanel(context),
                            ),
                          ],
                        ),
                      )
                    : ListView(
                        key: const Key('plugins_full_page_list'),
                        padding: const EdgeInsets.fromLTRB(16, 12, 16, 120),
                        children: [
                          _header(
                            context,
                            controller.activePluginCount,
                            repos.length,
                          ),
                          if (_statusMessage != null) ...[
                            const SizedBox(height: 10),
                            _statusBanner(context),
                          ],
                          const SizedBox(height: 14),
                          _sectionPills(context, includeFailover: true),
                          const SizedBox(height: 8),
                          switch (_activeSection) {
                            1 => _discoverTab(
                              context,
                              embedded: true,
                              gridColumns: gridColumns,
                            ),
                            2 => _failoverPanel(context, embedded: true),
                            _ => _installedTab(
                              context,
                              embedded: true,
                              gridColumns: gridColumns,
                            ),
                          },
                        ],
                      ),
              ),
            );
          },
        );
      },
    );
  }

  Widget _header(BuildContext context, int enabledCount, int repoCount) {
    final colors = context.theme.colors;
    return GlassSurface(
      borderRadius: BorderRadius.circular(20),
      accentBorderColor: colors.primary,
      padding: const EdgeInsets.all(16),
      child: Wrap(
        spacing: 12,
        runSpacing: 10,
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'SOURCES & EXTENSIONS',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 1.4,
                  color: colors.primary,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                'Plugins',
                style: TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.w800,
                  color: colors.foreground,
                ),
              ),
            ],
          ),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: colors.secondary.withValues(alpha: 0.72),
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: colors.border),
                ),
                child: Text(
                  '$enabledCount Active • $repoCount Repos',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: colors.foreground,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
              FButton(
                size: FButtonSizeVariant.sm,
                mainAxisSize: MainAxisSize.min,
                variant: FButtonVariant.outline,
                prefix: _isCheckingUpdates
                    ? const SizedBox(
                        width: 14,
                        height: 14,
                        child: FCircularProgress(),
                      )
                    : const Icon(FLucideIcons.refreshCw, size: 15),
                onPress: _isCheckingUpdates
                    ? null
                    : () async {
                        widget.controller.logger.info(
                          'Plugins: checking updates across '
                          '${controller.pluginRepositories.length} repository(ies)',
                        );
                        setState(() => _isCheckingUpdates = true);
                        for (final repo in controller.pluginRepositories) {
                          await controller.addPluginRepository(
                            repo.url.toString(),
                          );
                        }
                        if (mounted) {
                          setState(() => _isCheckingUpdates = false);
                        }
                        widget.controller.logger.info(
                          'Plugins: update check finished',
                        );
                      },
                child: const Text('Check Updates'),
              ),
              FButton(
                key: const Key('add_repo_button'),
                size: FButtonSizeVariant.sm,
                mainAxisSize: MainAxisSize.min,
                variant: FButtonVariant.primary,
                prefix: const Icon(FLucideIcons.plus, size: 15),
                onPress: () => _showAddRepoDialog(context),
                child: const Text('Add Repo'),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _sectionPills(BuildContext context, {required bool includeFailover}) {
    final sections = <String>[
      'Installed',
      'Discover',
      if (includeFailover) 'Failover',
    ];
    final current = _activeSection.clamp(0, sections.length - 1);
    return Wrap(
      key: const ValueKey('plugins_tabs'),
      spacing: 8,
      runSpacing: 8,
      children: [
        for (var i = 0; i < sections.length; i++)
          FButton(
            size: FButtonSizeVariant.sm,
            mainAxisSize: MainAxisSize.min,
            variant: current == i
                ? FButtonVariant.primary
                : FButtonVariant.outline,
            onPress: () {
              widget.controller.logger.info(
                'Plugins: opened section "${sections[i]}"',
              );
              setState(() => _activeSection = i);
            },
            child: Text(sections[i]),
          ),
      ],
    );
  }

  Widget _installedTab(
    BuildContext context, {
    bool embedded = false,
    int gridColumns = 1,
  }) {
    final all = controller.plugins;
    final builtIn = all
        .where((e) => !e.manifest.isExternal)
        .toList(growable: false);
    final external = all
        .where((e) => e.manifest.isExternal)
        .toList(growable: false);

    return ListView(
      shrinkWrap: embedded,
      physics: embedded ? const NeverScrollableScrollPhysics() : null,
      padding: embedded
          ? const EdgeInsets.only(top: 6)
          : const EdgeInsets.fromLTRB(0, 12, 0, 140),
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: FTile(
            key: const Key('plugins_downloads_summary'),
            prefix: const Icon(FLucideIcons.hardDriveDownload, size: 18),
            title: const Text('Offline Downloads'),
            subtitle: const Text(
              'Tracks saved from Mornye plugins into your local library',
            ),
            suffix: FBadge(
              variant: FBadgeVariant.secondary,
              child: Text('${controller.downloadedTrackCount} offline'),
            ),
          ),
        ),
        GlassSurface(
          key: const Key('plugins_pipeline_banner'),
          borderRadius: BorderRadius.circular(16),
          accentBorderColor: context.theme.colors.primary,
          opacity: 0.72,
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: context.theme.colors.primary.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  FLucideIcons.shieldCheck,
                  size: 20,
                  color: context.theme.colors.primary,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Sandboxed Metadata & Audio Pipeline',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${builtIn.length} core sources • ${external.length} .mplug extensions • Automatic fallback ${controller.smartReplaceEnabled ? "ON" : "OFF"}',
                      style: TextStyle(
                        fontSize: 11,
                        color: context.theme.colors.mutedForeground,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              FButton(
                size: FButtonSizeVariant.xs,
                mainAxisSize: MainAxisSize.min,
                variant: FButtonVariant.outline,
                onPress: () => _showAddRepoDialog(context),
                child: const Text('+ Repo'),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        _groupTitle(context, 'BUILT-IN & SELF-HOSTED SOURCES'),
        const SizedBox(height: 8),
        if (builtIn.isEmpty)
          FAlert(
            icon: const Icon(FLucideIcons.hardDrive),
            title: const Text('No built-in sources registered'),
            subtitle: const Text(
              'Built-in local and protocol plugins appear here.',
            ),
          )
        else
          _pluginGrid(context, builtIn, columns: gridColumns),
        const SizedBox(height: 20),
        _groupTitle(context, 'EXTERNAL SANDBOX PLUGINS'),
        const SizedBox(height: 8),
        if (external.isEmpty)
          FAlert(
            icon: const Icon(FLucideIcons.boxes),
            title: const Text('No external sandbox plugins installed'),
            subtitle: const Text(
              'Third-party streaming extensions run isolated from your local files and database.',
            ),
          )
        else
          _pluginGrid(context, external, columns: gridColumns),
      ],
    );
  }

  Widget _pluginGrid(
    BuildContext context,
    List<({PluginManifest manifest, bool enabled})> entries, {
    required int columns,
  }) {
    if (columns <= 1) {
      return Column(
        children: [
          for (final entry in entries) ...[
            _pluginCard(context, entry.manifest, entry.enabled),
            const SizedBox(height: 10),
          ],
        ],
      );
    }
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: columns,
        mainAxisSpacing: 12,
        crossAxisSpacing: 12,
        mainAxisExtent: 176,
      ),
      itemCount: entries.length,
      itemBuilder: (context, index) => RepaintBoundary(
        child: _pluginCard(
          context,
          entries[index].manifest,
          entries[index].enabled,
        ),
      ),
    );
  }

  Widget _pluginCard(
    BuildContext context,
    PluginManifest manifest,
    bool enabled,
  ) {
    final colors = context.theme.colors;
    final health = controller.pluginHealthFor(manifest.id);
    final isCoreLocal = manifest.id == 'local';
    final statusColor = switch (health) {
      PluginHealthStatus.connected => const Color(0xFF10B981),
      PluginHealthStatus.unconfigured => const Color(0xFFF59E0B),
      PluginHealthStatus.error => colors.destructive,
      PluginHealthStatus.disabled => colors.mutedForeground,
    };
    final statusLabel = pluginHealthLabel(health);

    return GlassSurface(
      borderRadius: BorderRadius.circular(16),
      blurSigma: 0.0,
      accentBorderColor: health == PluginHealthStatus.error
          ? colors.destructive
          : (enabled ? colors.primary : null),
      padding: const EdgeInsets.all(12),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 132),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: colors.muted,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(
                    _iconForPlugin(manifest.id),
                    size: 18,
                    color: enabled ? colors.primary : colors.mutedForeground,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        manifest.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(
                        'v${manifest.version} • ${manifest.author}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 11,
                          color: colors.mutedForeground,
                        ),
                      ),
                    ],
                  ),
                ),
                if (isCoreLocal)
                  FBadge(
                    variant: FBadgeVariant.secondary,
                    child: const Text(
                      'CORE',
                      style: TextStyle(fontSize: 10, height: 1.1),
                    ),
                  )
                else
                  FSwitch(
                    key: Key('plugin_switch_${manifest.id}'),
                    value: enabled,
                    onChange: (val) =>
                        controller.togglePlugin(manifest.id, val),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            SizedBox(
              height: 26,
              child: ListView(
                scrollDirection: Axis.horizontal,
                children: [
                  if (manifest.isExternal)
                    Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: FBadge(
                        variant: FBadgeVariant.secondary,
                        child: const Text(
                          'SANDBOX',
                          style: TextStyle(fontSize: 10, height: 1.1),
                        ),
                      ),
                    ),
                  if (manifest.capabilities.contains(
                    PluginCapability.audioSource,
                  ))
                    Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: FBadge(
                        key: Key('plugin_download_badge_${manifest.id}'),
                        variant: FBadgeVariant.secondary,
                        child: const Text(
                          'Stream & Download',
                          style: TextStyle(fontSize: 11, height: 1.1),
                        ),
                      ),
                    ),
                  for (final cap in manifest.capabilities.take(3))
                    Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: FBadge(
                        variant: FBadgeVariant.outline,
                        child: Text(
                          _capLabel(cap),
                          style: const TextStyle(fontSize: 11, height: 1.1),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Container(
                  width: 8,
                  height: 8,
                  decoration: BoxDecoration(
                    color: statusColor,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 6),
                Text(
                  statusLabel,
                  style: TextStyle(fontSize: 11, color: colors.mutedForeground),
                ),
                const Spacer(),
                if (manifest.configSchema.isNotEmpty)
                  FButton(
                    key: Key('configure_plugin_${manifest.id}'),
                    size: FButtonSizeVariant.xs,
                    mainAxisSize: MainAxisSize.min,
                    variant: FButtonVariant.outline,
                    prefix: const Icon(
                      FLucideIcons.slidersHorizontal,
                      size: 13,
                    ),
                    onPress: () => _openConfigDrawer(context, manifest),
                    child: const Text('Configure'),
                  ),
                if (manifest.isExternal)
                  FPopoverMenu(
                    menu: [
                      FItemGroup(
                        children: [
                          FItem(
                            prefix: const Icon(
                              FLucideIcons.shieldCheck,
                              size: 14,
                            ),
                            title: const Text('Permissions & Domains'),
                            onPress: () => _showAllowlistDialog(
                              context,
                              manifest,
                              readOnly: true,
                            ),
                          ),
                          FItem(
                            prefix: const Icon(FLucideIcons.trash2, size: 14),
                            title: const Text('Uninstall'),
                            onPress: () =>
                                controller.uninstallPlugin(manifest.id),
                          ),
                        ],
                      ),
                    ],
                    builder: (context, popover, _) => FButton.icon(
                      variant: FButtonVariant.ghost,
                      size: FButtonSizeVariant.xs,
                      onPress: popover.toggle,
                      child: const Icon(
                        FLucideIcons.ellipsisVertical,
                        size: 14,
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _discoverTab(
    BuildContext context, {
    bool embedded = false,
    int gridColumns = 1,
  }) {
    final colors = context.theme.colors;
    final repos = controller.pluginRepositories;
    final q = _catalogQuery.text.trim().toLowerCase();
    final filteredCatalog = controller.catalogPlugins
        .where((item) {
          final matchesCap =
              _capabilityFilter == null ||
              item.manifest.capabilities.contains(_capabilityFilter);
          final matchesText =
              q.isEmpty ||
              item.manifest.name.toLowerCase().contains(q) ||
              item.description.toLowerCase().contains(q);
          return matchesCap && matchesText;
        })
        .toList(growable: false);

    return ListView(
      shrinkWrap: embedded,
      physics: embedded ? const NeverScrollableScrollPhysics() : null,
      padding: embedded
          ? const EdgeInsets.only(top: 6)
          : const EdgeInsets.fromLTRB(0, 12, 0, 140),
      children: [
        if (repos.isNotEmpty) ...[
          _groupTitle(context, 'CONFIGURED REPOSITORIES'),
          const SizedBox(height: 8),
          SizedBox(
            height: 62,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: repos.length,
              separatorBuilder: (_, _) => const SizedBox(width: 8),
              itemBuilder: (context, i) {
                final repo = repos[i];
                return FCard(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              repo.name,
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            Text(
                              repo.url.host,
                              style: TextStyle(
                                fontSize: 11,
                                color: colors.mutedForeground,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(width: 8),
                        FButton.icon(
                          variant: FButtonVariant.ghost,
                          size: FButtonSizeVariant.xs,
                          onPress: () =>
                              controller.removePluginRepository(repo.id),
                          child: const Icon(FLucideIcons.trash2, size: 14),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 14),
        ],
        FTextField(
          control: FTextFieldControl.managed(
            controller: _catalogQuery,
            onChange: (value) {
              widget.controller.logger.info(
                'Plugin catalog: search "${value.text}"',
              );
              setState(() {});
            },
          ),
          hint: 'Search plugins by name or capability...',
          clearable: (v) => v.text.isNotEmpty,
        ),
        const SizedBox(height: 10),
        SizedBox(
          height: 34,
          child: ListView(
            scrollDirection: Axis.horizontal,
            children: [
              FButton(
                size: FButtonSizeVariant.xs,
                mainAxisSize: MainAxisSize.min,
                variant: _capabilityFilter == null
                    ? FButtonVariant.primary
                    : FButtonVariant.outline,
                onPress: () {
                  widget.controller.logger.info(
                    'Plugin catalog: capability filter -> All',
                  );
                  setState(() => _capabilityFilter = null);
                },
                child: const Text('All'),
              ),
              const SizedBox(width: 6),
              for (final cap in PluginCapability.values) ...[
                FButton(
                  size: FButtonSizeVariant.xs,
                  mainAxisSize: MainAxisSize.min,
                  variant: _capabilityFilter == cap
                      ? FButtonVariant.primary
                      : FButtonVariant.outline,
                  onPress: () {
                    widget.controller.logger.info(
                      'Plugin catalog: capability filter -> ${_capLabel(cap)}',
                    );
                    setState(() => _capabilityFilter = cap);
                  },
                  child: Text(_capLabel(cap)),
                ),
                const SizedBox(width: 6),
              ],
            ],
          ),
        ),
        const SizedBox(height: 14),
        if (filteredCatalog.isEmpty)
          FAlert(
            icon: const Icon(FLucideIcons.compass),
            title: const Text('No repository plugins available'),
            subtitle: const Text(
              'Add a signed repository URL to discover external plugins.',
            ),
          )
        else if (gridColumns >= 2)
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: gridColumns,
              mainAxisSpacing: 12,
              crossAxisSpacing: 12,
              mainAxisExtent: 132,
            ),
            itemCount: filteredCatalog.length,
            itemBuilder: (context, index) {
              final item = filteredCatalog[index];
              return RepaintBoundary(
                child: _catalogCard(context, item, colors),
              );
            },
          )
        else
          for (final item in filteredCatalog) ...[
            _catalogCard(context, item, colors),
            const SizedBox(height: 10),
          ],
      ],
    );
  }

  Widget _catalogCard(
    BuildContext context,
    PluginCatalogItem item,
    FColors colors,
  ) {
    return FCard(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${item.manifest.name} v${item.manifest.version}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    item.description,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12,
                      color: colors.mutedForeground,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    '${item.manifest.allowedDomains.length} declared domains',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11,
                      color: colors.mutedForeground,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            if (item.hasUpdate)
              FButton(
                key: Key('install_catalog_${item.manifest.id}'),
                size: FButtonSizeVariant.xs,
                mainAxisSize: MainAxisSize.min,
                variant: FButtonVariant.outline,
                onPress: () => _showAllowlistDialog(
                  context,
                  item.manifest,
                  repositoryUrl: item.downloadUrl?.toString(),
                  onConfirm: () => _installWithFeedback(item),
                ),
                child: const Text('Update'),
              )
            else if (item.isInstalled)
              FBadge(
                variant: FBadgeVariant.secondary,
                child: const Text('Installed'),
              )
            else
              FButton(
                key: Key('install_catalog_${item.manifest.id}'),
                size: FButtonSizeVariant.xs,
                mainAxisSize: MainAxisSize.min,
                variant: FButtonVariant.primary,
                onPress: () => _showAllowlistDialog(
                  context,
                  item.manifest,
                  repositoryUrl: item.downloadUrl?.toString(),
                  onConfirm: () => _installWithFeedback(item),
                ),
                child: const Text('Install'),
              ),
          ],
        ),
      ),
    );
  }

  Widget _failoverPanel(BuildContext context, {bool embedded = false}) {
    final colors = context.theme.colors;
    final priorityIds = controller.smartReplacePriorityIds;

    return ListView(
      shrinkWrap: embedded,
      physics: embedded ? const NeverScrollableScrollPhysics() : null,
      padding: embedded
          ? const EdgeInsets.only(top: 6)
          : const EdgeInsets.fromLTRB(0, 12, 0, 140),
      children: [
        FCard(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Expanded(
                      child: Text(
                        'Automatic fallback',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    FSwitch(
                      key: const Key('smart_replace_switch'),
                      value: controller.smartReplaceEnabled,
                      onChange: controller.toggleSmartReplace,
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  'If a source fails, try the next one in your priority order.',
                  style: TextStyle(fontSize: 12, color: colors.mutedForeground),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 10),
        SizedBox(
          height: (priorityIds.length * 64.0).clamp(160.0, 520.0),
          child: Overlay(
            initialEntries: [
              OverlayEntry(
                builder: (context) => ReorderableList(
                  key: const Key('smart_replace_priority_list'),
                  itemCount: priorityIds.length,
                  onReorderItem: controller.reorderPluginPriority,
                  itemBuilder: (context, index) {
                    final id = priorityIds[index];
                    final entry = controller.plugins
                        .where((p) => p.manifest.id == id)
                        .firstOrNull;
                    final name = entry?.manifest.name ?? id;
                    return Padding(
                      key: ValueKey('priority:$id'),
                      padding: const EdgeInsets.only(bottom: 6),
                      child: FTile(
                        prefix: FBadge(
                          variant: FBadgeVariant.secondary,
                          child: Text('#${index + 1}'),
                        ),
                        title: Text(name),
                        subtitle: Text(
                          id == 'local' ? 'Lossless preferred' : 'Stream',
                        ),
                        suffix: ReorderableDragStartListener(
                          index: index,
                          child: const Icon(
                            FLucideIcons.gripVertical,
                            size: 16,
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        FButton(
          key: const Key('test_smart_replace_button'),
          size: FButtonSizeVariant.sm,
          variant: FButtonVariant.outline,
          prefix: const Icon(FLucideIcons.zap, size: 14),
          onPress: () async {
            final res = await controller.testSmartReplaceMatch();
            if (mounted) {
              setState(() => _matchResults = res);
            }
          },
          child: const Text('Test Match'),
        ),
        if (_matchResults != null && _matchResults!.isNotEmpty) ...[
          const SizedBox(height: 8),
          FCard(
            child: Padding(
              padding: const EdgeInsets.all(10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (final m in _matchResults!)
                    Text(
                      '${m.pluginName}: ${m.latencyMs}ms • ${(m.confidence * 100).round()}% Match',
                      style: TextStyle(
                        fontSize: 11,
                        color: colors.mutedForeground,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }

  Future<void> _openConfigDrawer(
    BuildContext context,
    PluginManifest manifest,
  ) {
    final wide = MediaQuery.sizeOf(context).width >= 840;
    return showFSheet<void>(
      context: context,
      side: wide ? FLayout.rtl : FLayout.btt,
      builder: (sheetCtx) => _PluginConfigDrawer(
        manifest: manifest,
        initialValues: controller.pluginConfigFor(manifest.id),
        wide: wide,
        onTestConnection: (values) =>
            controller.testPluginConnection(manifest.id, values),
        onSave: (values) async {
          await controller.savePluginConfig(manifest.id, values);
          if (sheetCtx.mounted) Navigator.of(sheetCtx).pop();
        },
      ),
    );
  }

  Future<void> _showAllowlistDialog(
    BuildContext context,
    PluginManifest manifest, {
    bool readOnly = false,
    String? repositoryUrl,
    Future<void> Function()? onConfirm,
  }) {
    final hasWildcardDomain = manifest.allowedDomains.any(
      (d) => d.trim().isEmpty || d.contains('*'),
    );
    return showFDialog<void>(
      context: context,
      builder: (dialogCtx, style, animation) => Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 460),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: FCard(
              child: Padding(
                padding: const EdgeInsets.all(18),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    FAlert(
                      key: const Key('sandbox_allowlist_alert'),
                      icon: const Icon(FLucideIcons.lock),
                      variant: hasWildcardDomain
                          ? FAlertVariant.destructive
                          : FAlertVariant.primary,
                      title: Text('${manifest.name} Domain Allowlist'),
                      subtitle: Text(
                        hasWildcardDomain
                            ? 'Wildcard domains are rejected for security.'
                            : manifest.allowedDomains.isEmpty
                            ? 'No external network domains declared.'
                            : 'This plugin can connect to: ${manifest.allowedDomains.join(', ')}.',
                      ),
                    ),
                    if (repositoryUrl != null && repositoryUrl.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Text(
                        'Source: $repositoryUrl',
                        key: const Key('allowlist_repo_url'),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 11,
                          color: context.theme.colors.primary,
                        ),
                      ),
                    ],
                    const SizedBox(height: 12),
                    Text(
                      'This plugin runs inside an isolated sandbox with zero access to your local files, SQLite database, or credentials outside the domains listed above.',
                      style: TextStyle(
                        fontSize: 12,
                        color: context.theme.colors.mutedForeground,
                      ),
                    ),
                    const SizedBox(height: 16),
                    Wrap(
                      alignment: WrapAlignment.end,
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        FButton(
                          variant: FButtonVariant.ghost,
                          size: FButtonSizeVariant.sm,
                          mainAxisSize: MainAxisSize.min,
                          onPress: () => Navigator.of(dialogCtx).pop(),
                          child: Text(readOnly ? 'Close' : 'Cancel'),
                        ),
                        if (!readOnly && onConfirm != null)
                          FButton(
                            key: const Key('confirm_allow_install_button'),
                            variant: FButtonVariant.primary,
                            size: FButtonSizeVariant.sm,
                            mainAxisSize: MainAxisSize.min,
                            onPress: hasWildcardDomain
                                ? null
                                : () async {
                                    Navigator.of(dialogCtx).pop();
                                    await onConfirm();
                                  },
                            child: const Text('Install'),
                          ),
                      ],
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

  Future<void> _installWithFeedback(PluginCatalogItem item) async {
    setState(() {
      _statusIsError = false;
      _statusMessage = 'Installing ${item.manifest.name}…';
    });
    try {
      await controller.installCatalogPlugin(item);
      if (!mounted) return;
      setState(() {
        _statusIsError = false;
        _statusMessage =
            'Installed ${item.manifest.name}. Ready in Installed tab.';
      });
    } on Object catch (e) {
      if (!mounted) return;
      setState(() {
        _statusIsError = true;
        _statusMessage = 'Failed to install ${item.manifest.name}: $e';
      });
    }
  }

  Widget _statusBanner(BuildContext context) {
    return FAlert(
      key: const Key('plugins_status_banner'),
      variant: _statusIsError
          ? FAlertVariant.destructive
          : FAlertVariant.primary,
      icon: Icon(
        _statusIsError ? FLucideIcons.triangleAlert : FLucideIcons.circleCheck,
      ),
      title: Text(_statusMessage ?? ''),
      subtitle: Align(
        alignment: Alignment.centerRight,
        child: FButton(
          size: FButtonSizeVariant.xs,
          mainAxisSize: MainAxisSize.min,
          variant: FButtonVariant.ghost,
          onPress: () => setState(() => _statusMessage = null),
          child: const Text('Dismiss'),
        ),
      ),
    );
  }

  Future<void> _showAddRepoDialog(BuildContext context) {
    final urlController = TextEditingController();
    var isSubmitting = false;
    String? errorMsg;
    return showFDialog<void>(
      context: context,
      builder: (dialogCtx, style, animation) => StatefulBuilder(
        builder: (dialogCtx, setDialogState) => Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 440),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: FCard(
                child: Padding(
                  padding: const EdgeInsets.all(18),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Text(
                        'Add External Repository',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Enter a registry.json, repo.json, or GitHub extensions folder URL (e.g. Mornye-Extension).',
                        style: TextStyle(
                          fontSize: 12,
                          color: dialogCtx.theme.colors.mutedForeground,
                        ),
                      ),
                      const SizedBox(height: 10),
                      FTextField(
                        key: const Key('add_repo_url_field'),
                        control: FTextFieldControl.managed(
                          controller: urlController,
                        ),
                        hint: 'https://github.com/mornyeapp/Mornye-Extension/tree/main/extensions',
                        label: const Text('Repository URL'),
                      ),
                      if (errorMsg != null) ...[
                        const SizedBox(height: 10),
                        FAlert(
                          key: const Key('add_repo_error_alert'),
                          variant: FAlertVariant.destructive,
                          icon: const Icon(FLucideIcons.triangleAlert),
                          title: const Text('Could not add repository'),
                          subtitle: Text(errorMsg!),
                        ),
                      ],
                      const SizedBox(height: 14),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          FButton(
                            variant: FButtonVariant.ghost,
                            size: FButtonSizeVariant.sm,
                            mainAxisSize: MainAxisSize.min,
                            onPress: isSubmitting
                                ? null
                                : () => Navigator.of(dialogCtx).pop(),
                            child: const Text('Cancel'),
                          ),
                          const SizedBox(width: 8),
                          FButton(
                            key: const Key('submit_add_repo_button'),
                            variant: FButtonVariant.primary,
                            size: FButtonSizeVariant.sm,
                            mainAxisSize: MainAxisSize.min,
                            onPress: isSubmitting
                                ? null
                                : () async {
                                    final url = urlController.text.trim();
                                    final parsed = Uri.tryParse(url);
                                    if (url.isEmpty ||
                                        parsed == null ||
                                        !parsed.hasScheme ||
                                        parsed.host.isEmpty) {
                                      setDialogState(() {
                                        errorMsg = 'Please enter a valid https:// repository URL.';
                                      });
                                      return;
                                    }
                                    setDialogState(() {
                                      isSubmitting = true;
                                      errorMsg = null;
                                    });
                                    try {
                                      final beforeCount =
                                          controller.catalogPlugins.length;
                                      await controller.addPluginRepository(url);
                                      final addedCount =
                                          controller.catalogPlugins.length -
                                          beforeCount;
                                      if (dialogCtx.mounted) {
                                        Navigator.of(dialogCtx).pop();
                                      }
                                      if (mounted) {
                                        setState(() {
                                          _activeSection = 1;
                                          _statusIsError = false;
                                          _statusMessage = addedCount > 0
                                              ? 'Added repository ${parsed.host} ($addedCount new extensions).'
                                              : 'Synced repository ${parsed.host}.';
                                        });
                                      }
                                    } on Object catch (e) {
                                      setDialogState(() {
                                        isSubmitting = false;
                                        errorMsg = e.toString();
                                      });
                                    }
                                  },
                            child: Text(
                              isSubmitting ? 'Fetching…' : 'Add Repository',
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _groupTitle(BuildContext context, String text) => Text(
    text,
    style: TextStyle(
      fontSize: 11,
      fontWeight: FontWeight.w700,
      letterSpacing: 1.2,
      color: context.theme.colors.mutedForeground,
    ),
  );

  IconData _iconForPlugin(String id) => switch (id) {
    'local' => FLucideIcons.hardDrive,
    'opensubsonic' || 'jellyfin' => FLucideIcons.server,
    'radio_browser' => FLucideIcons.radio,
    'webdav' => FLucideIcons.cloud,
    _ => FLucideIcons.disc3,
  };

  String _capLabel(PluginCapability cap) => capabilityLabel(cap);
}

class _PluginConfigDrawer extends StatefulWidget {
  const _PluginConfigDrawer({
    required this.manifest,
    required this.initialValues,
    required this.wide,
    required this.onTestConnection,
    required this.onSave,
  });

  final PluginManifest manifest;
  final Map<String, String> initialValues;
  final bool wide;
  final Future<({bool ok, String message})> Function(Map<String, String> values)
  onTestConnection;
  final Future<void> Function(Map<String, String> values) onSave;

  @override
  State<_PluginConfigDrawer> createState() => _PluginConfigDrawerState();
}

class _PluginConfigDrawerState extends State<_PluginConfigDrawer> {
  final Map<String, TextEditingController> _textControllers = {};
  final Map<String, String> _values = {};
  final Set<String> _revealedSecrets = {};
  ({bool ok, String message})? _testResult;

  @override
  void initState() {
    super.initState();
    for (final field in widget.manifest.configSchema) {
      final init = widget.initialValues[field.key] ?? field.defaultValue ?? '';
      _values[field.key] = init;
      if (field.type == PluginFieldType.text ||
          field.type == PluginFieldType.url ||
          field.type == PluginFieldType.secret) {
        _textControllers[field.key] = TextEditingController(text: init);
      }
    }
  }

  @override
  void dispose() {
    for (final c in _textControllers.values) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.theme.colors;
    return Container(
      width: widget.wide ? 420 : null,
      height: widget.wide ? null : MediaQuery.sizeOf(context).height * 0.85,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: colors.background,
        borderRadius: widget.wide
            ? const BorderRadius.horizontal(left: Radius.circular(20))
            : const BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Configure ${widget.manifest.name}',
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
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
            const SizedBox(height: 14),
            Expanded(
              child: ListView(
                children: [
                  for (final field in widget.manifest.configSchema) ...[
                    _buildField(context, field),
                    const SizedBox(height: 12),
                  ],
                  if (_testResult != null)
                    FAlert(
                      icon: Icon(
                        _testResult!.ok
                            ? FLucideIcons.check
                            : FLucideIcons.triangleAlert,
                      ),
                      title: Text(
                        _testResult!.ok ? 'Connection OK' : 'Connection Failed',
                      ),
                      subtitle: Text(_testResult!.message),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: FButton.raw(
                    key: const Key('plugin_test_connection_button'),
                    variant: FButtonVariant.outline,
                    onPress: () async {
                      final res = await widget.onTestConnection(_values);
                      if (mounted) {
                        setState(() => _testResult = res);
                      }
                    },
                    child: const Padding(
                      padding: EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 10,
                      ),
                      child: Center(
                        child: Text(
                          'Test Connection',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: FButton.raw(
                    key: const Key('plugin_save_config_button'),
                    variant: FButtonVariant.primary,
                    onPress: () => widget.onSave(_values),
                    child: const Padding(
                      padding: EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 10,
                      ),
                      child: Center(
                        child: Text(
                          'Save & Enable',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildField(BuildContext context, PluginConfigField field) {
    switch (field.type) {
      case PluginFieldType.text:
      case PluginFieldType.url:
      case PluginFieldType.secret:
        final isSecret = field.type == PluginFieldType.secret;
        final revealed = _revealedSecrets.contains(field.key);
        return FTextField(
          key: Key('plugin_field_${field.key}'),
          control: FTextFieldControl.managed(
            controller: _textControllers[field.key],
            onChange: (v) => _values[field.key] = v.text,
          ),
          label: Text(field.label),
          hint: field.hint,
          obscureText: isSecret && !revealed,
          suffixBuilder: isSecret
              ? (context, style, variants) => FButton.icon(
                  variant: FButtonVariant.ghost,
                  size: FButtonSizeVariant.xs,
                  onPress: () => setState(() {
                    if (revealed) {
                      _revealedSecrets.remove(field.key);
                    } else {
                      _revealedSecrets.add(field.key);
                    }
                  }),
                  child: Icon(
                    revealed ? FLucideIcons.eyeOff : FLucideIcons.eye,
                    size: 14,
                  ),
                )
              : null,
        );
      case PluginFieldType.toggle:
        final current = (_values[field.key] ?? 'false') == 'true';
        return FTile(
          key: Key('plugin_field_${field.key}'),
          title: Text(field.label),
          suffix: FSwitch(
            value: current,
            onChange: (val) =>
                setState(() => _values[field.key] = val.toString()),
          ),
        );
      case PluginFieldType.select:
        final selected = _values[field.key] ?? '';
        return Column(
          key: Key('plugin_field_${field.key}'),
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              field.label,
              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final option in field.options)
                  FButton(
                    size: FButtonSizeVariant.xs,
                    mainAxisSize: MainAxisSize.min,
                    variant: selected == option
                        ? FButtonVariant.primary
                        : FButtonVariant.outline,
                    onPress: () => setState(() => _values[field.key] = option),
                    child: Text(option),
                  ),
              ],
            ),
          ],
        );
    }
  }
}
