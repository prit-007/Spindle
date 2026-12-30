import 'dart:async';

import 'package:app_ui/src/player_controller.dart';
import 'package:app_ui/src/screens/backup_restore_view.dart';
import 'package:app_ui/src/theme/studio_dark_theme.dart';
import 'package:app_ui/src/widgets/eq_panel.dart';
import 'package:app_ui/src/widgets/layout_editor_sheet.dart';
import 'package:app_ui/src/widgets/library_folders_dialog.dart';
import 'package:app_ui/src/widgets/studio_mood_painter.dart';
import 'package:app_ui/src/widgets/studio_page_route.dart';
import 'package:core_domain/core_domain.dart';
import 'package:flutter/widgets.dart';
import 'package:forui/forui.dart';

/// Shared calm, non-boxy scaffold for dedicated Settings sub-pages.
class SettingsSubpageScaffold extends StatelessWidget {
  const SettingsSubpageScaffold({
    required this.controller,
    required this.title,
    required this.subtitle,
    required this.children,
    super.key,
  });

  final PlayerController controller;
  final String title;
  final String subtitle;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([
        controller.settingsListenable,
        controller.updateStateListenable,
      ]),
      builder: (context, _) {
        final colors = context.theme.colors;
        final accent = controller.activeAccentColor(colors.primary);
        return FScaffold(
          child: SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 960),
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 72),
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(18),
                      child: CustomPaint(
                        painter: StudioMoodWavePainter(
                          accent: accent,
                          seed: title.hashCode,
                        ),
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(8, 12, 16, 16),
                          child: Row(
                            children: [
                              FButton.icon(
                                key: const Key('settings_subpage_back_btn'),
                                variant: FButtonVariant.ghost,
                                size: FButtonSizeVariant.sm,
                                onPress: () => Navigator.of(context).pop(),
                                child: const Icon(
                                  FLucideIcons.arrowLeft,
                                  size: 18,
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      title,
                                      style: TextStyle(
                                        fontSize: 20,
                                        fontWeight: FontWeight.w800,
                                        color: colors.foreground,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      subtitle,
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: colors.mutedForeground,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    ...children,
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Dedicated Playback & DSP sub-page.
class PlaybackSettingsPage extends StatelessWidget {
  const PlaybackSettingsPage({required this.controller, super.key});

  final PlayerController controller;

  @override
  Widget build(BuildContext context) {
    final dsp = controller.dspProfile;
    final colors = context.theme.colors;
    return SettingsSubpageScaffold(
      controller: controller,
      title: 'Playback & DSP',
      subtitle:
          'Audio engine, loudness, crossfade, bit-perfect, and 10-band EQ',
      children: [
        FTileGroup(
          label: const Text('Output & Transitions'),
          children: [
            FTile(
              prefix: const Icon(FLucideIcons.audioWaveform, size: 17),
              title: const Text('Bit-perfect output'),
              subtitle: Text(
                dsp.bitPerfect
                    ? 'Bit-perfect is on, so EQ, ReplayGain, and speed processing are bypassed'
                    : 'Allow DSP processing (EQ, loudness, speed)',
              ),
              suffix: FSwitch(
                value: dsp.bitPerfect,
                onChange: controller.setBitPerfect,
              ),
            ),
            FTile(
              key: const Key('settings_exclusive_mode_tile'),
              prefix: const Icon(FLucideIcons.disc3, size: 17),
              title: const Text('Exclusive hardware output'),
              subtitle: const Text(
                'Bypass OS mixer (WASAPI / CoreAudio hog / ALSA direct) for USB DACs',
              ),
              suffix: FSwitch(
                value: controller.exclusiveModeEnabled,
                onChange: (v) => unawaited(controller.setExclusiveMode(v)),
              ),
            ),
            FTile(
              key: const Key('settings_output_device_tile'),
              prefix: const Icon(FLucideIcons.speaker, size: 17),
              title: const Text('Audio output device'),
              subtitle: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    controller.selectedOutputDeviceId ??
                        'System default (auto)',
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (final dev in controller.availableOutputDevices)
                        FButton(
                          size: FButtonSizeVariant.xs,
                          mainAxisSize: MainAxisSize.min,
                          variant:
                              (controller.selectedOutputDeviceId ?? 'auto') ==
                                  dev.id
                              ? FButtonVariant.primary
                              : FButtonVariant.outline,
                          onPress: () => unawaited(
                            controller.setAudioOutputDevice(
                              dev.id == 'auto' ? null : dev.id,
                            ),
                          ),
                          child: Text(dev.description),
                        ),
                    ],
                  ),
                ],
              ),
            ),
            FTile(
              prefix: const Icon(FLucideIcons.volume2, size: 17),
              title: const Text('Loudness normalization'),
              subtitle: const Text('Balance track loudness using ReplayGain'),
              suffix: FSwitch(
                value: dsp.loudnessNormalization,
                onChange: controller.setLoudnessNormalization,
              ),
            ),
            FTile(
              prefix: const Icon(FLucideIcons.blend, size: 17),
              title: const Text('Track transitions'),
              subtitle: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    dsp.crossfade == Duration.zero
                        ? 'Gapless playback active'
                        : 'Crossfade: ${dsp.crossfade.inSeconds}s',
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (final sec in const [0, 2, 5, 8, 12])
                        FButton(
                          size: FButtonSizeVariant.xs,
                          mainAxisSize: MainAxisSize.min,
                          variant: dsp.crossfade.inSeconds == sec
                              ? FButtonVariant.primary
                              : FButtonVariant.outline,
                          onPress: () =>
                              controller.setCrossfade(Duration(seconds: sec)),
                          child: Text(sec == 0 ? 'Gapless' : '${sec}s'),
                        ),
                    ],
                  ),
                ],
              ),
            ),
            FTile(
              prefix: const Icon(FLucideIcons.gauge, size: 17),
              title: const Text('Playback speed'),
              subtitle: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('${dsp.playbackSpeed.toStringAsFixed(2)}x'),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (final speed in const [0.75, 1.0, 1.25, 1.5, 2.0])
                        FButton(
                          size: FButtonSizeVariant.xs,
                          mainAxisSize: MainAxisSize.min,
                          variant: (dsp.playbackSpeed - speed).abs() < 0.01
                              ? FButtonVariant.primary
                              : FButtonVariant.outline,
                          onPress: () => controller.setPlaybackSpeed(speed),
                          child: Text('${speed}x'),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 18),
        Text(
          '10-Band Parametric Equalizer',
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w700,
            color: colors.foreground,
          ),
        ),
        const SizedBox(height: 8),
        FTile(
          prefix: const Icon(FLucideIcons.slidersVertical),
          title: const Text('Equalizer & Parametric DSP'),
          subtitle: const Text(
            'Open dedicated 10-band & parametric frequency canvas',
          ),
          suffix: const Icon(FLucideIcons.chevronRight, size: 16),
          onPress: () => Navigator.of(context).push(
            StudioPageRoute<void>(
              origin: StudioPageRoute.originFromContext(context),
              builder: (_) => EqualizerSettingsPage(controller: controller),
            ),
          ),
        ),
        const SizedBox(height: 12),
        RepaintBoundary(
          child: EqPanel(
            profile: dsp,
            selectedPreset: controller.selectedPreset,
            onSelectPreset: controller.applyEqPreset,
            onBandChanged: controller.setEqBandGain,
            onFrequencyChanged: controller.setEqBandFrequency,
            onQChanged: controller.setEqBandQ,
            onReset: () => controller.applyEqPreset(EqPreset.flat),
          ),
        ),
      ],
    );
  }
}

/// Dedicated full-screen Equalizer & Parametric DSP sub-page.
class EqualizerSettingsPage extends StatelessWidget {
  const EqualizerSettingsPage({required this.controller, super.key});

  final PlayerController controller;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([
        controller.settingsListenable,
        controller.updateStateListenable,
      ]),
      builder: (context, _) {
        final dsp = controller.dspProfile;
        return FScaffold(
          header: FHeader.nested(
            title: const Text('Equalizer & DSP'),
            prefixes: [
              FHeaderAction.back(onPress: () => Navigator.of(context).pop()),
            ],
          ),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 48),
            children: [
              RepaintBoundary(
                child: EqPanel(
                  profile: dsp,
                  selectedPreset: controller.selectedPreset,
                  onSelectPreset: controller.applyEqPreset,
                  onBandChanged: controller.setEqBandGain,
                  onFrequencyChanged: controller.setEqBandFrequency,
                  onQChanged: controller.setEqBandQ,
                  onReset: () => controller.applyEqPreset(EqPreset.flat),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

/// Dedicated Appearance, Moodwise Theme & Turntable Personalization sub-page.
class AppearanceSettingsPage extends StatelessWidget {
  const AppearanceSettingsPage({required this.controller, super.key});

  final PlayerController controller;

  @override
  Widget build(BuildContext context) {
    final colors = context.theme.colors;
    return SettingsSubpageScaffold(
      controller: controller,
      title: 'Appearance & Mood',
      subtitle: 'Moodwise track colors, accent palette, and turntable platter',
      children: [
        FTileGroup(
          label: const Text('Studio Theme & Mood'),
          children: [
            FTile(
              prefix: const Icon(FLucideIcons.sparkles, size: 17),
              title: const Text('Moodwise track theme'),
              subtitle: const Text(
                'Smoothly adapt accent & studio aura to the playing song or album art',
              ),
              suffix: FSwitch(
                value: controller.dynamicAccentEnabled,
                onChange: controller.setDynamicAccentEnabled,
              ),
            ),
            FTile(
              prefix: const Icon(FLucideIcons.palette, size: 17),
              title: const Text('Base style preset'),
              subtitle: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (final preset in PlayerThemePreset.values)
                        FButton(
                          size: FButtonSizeVariant.xs,
                          mainAxisSize: MainAxisSize.min,
                          variant: controller.themePreset == preset
                              ? FButtonVariant.primary
                              : FButtonVariant.outline,
                          onPress: () => controller.setThemePreset(preset),
                          child: Text(preset.label),
                        ),
                    ],
                  ),
                ],
              ),
            ),
            FTile(
              prefix: const Icon(FLucideIcons.swatchBook, size: 17),
              title: const Text('Accent color & Platter finish'),
              subtitle: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      for (final swatch in StudioAccentSwatch.all)
                        GestureDetector(
                          key: Key('accent_swatch_${swatch.key}'),
                          onTap: () =>
                              controller.setCustomAccentColor(swatch.color),
                          child: Semantics(
                            label: swatch.label,
                            button: true,
                            selected:
                                controller.customAccentColor == swatch.color,
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 220),
                              curve: Curves.easeOutCubic,
                              width: 28,
                              height: 28,
                              decoration: BoxDecoration(
                                color: swatch.color,
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color:
                                      controller.customAccentColor ==
                                          swatch.color
                                      ? colors.foreground
                                      : colors.border,
                                  width:
                                      controller.customAccentColor ==
                                          swatch.color
                                      ? 2.5
                                      : 1.0,
                                ),
                              ),
                            ),
                          ),
                        ),
                      if (controller.customAccentColor != null)
                        FButton(
                          size: FButtonSizeVariant.xs,
                          mainAxisSize: MainAxisSize.min,
                          variant: FButtonVariant.ghost,
                          onPress: () => controller.setCustomAccentColor(null),
                          child: const Text('Reset'),
                        ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (final finish in VinylFinish.values)
                        FButton(
                          key: Key('vinyl_finish_${finish.key}'),
                          size: FButtonSizeVariant.xs,
                          mainAxisSize: MainAxisSize.min,
                          variant: controller.vinylFinish == finish
                              ? FButtonVariant.primary
                              : FButtonVariant.outline,
                          onPress: () => controller.setVinylFinish(finish),
                          child: Text(finish.label),
                        ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  FTextField(
                    key: const Key('listener_name_field'),
                    control: FTextFieldControl.managed(
                      initial: TextEditingValue(text: controller.listenerName),
                      onChange: (value) =>
                          controller.setListenerName(value.text),
                    ),
                    label: const Text('Listening room name'),
                    hint: 'e.g. Alex (optional)',
                  ),
                ],
              ),
            ),
            FTile(
              prefix: const Icon(FLucideIcons.image, size: 17),
              title: const Text('Online artwork & artist lookup'),
              subtitle: const Text(
                'Fetch missing album art when offline tags lack covers',
              ),
              suffix: FSwitch(
                value: controller.onlineArtworkConsent,
                onChange: controller.setOnlineArtworkConsent,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

/// Dedicated Library, Folders & Storage sub-page.
class LibrarySettingsPage extends StatelessWidget {
  const LibrarySettingsPage({required this.controller, super.key});

  final PlayerController controller;

  @override
  Widget build(BuildContext context) {
    return SettingsSubpageScaffold(
      controller: controller,
      title: 'Library & Folders',
      subtitle: 'Choose music folders, exclude directories, and manage storage',
      children: [
        FTileGroup(
          label: const Text('Local Music Scanning'),
          children: [
            FTile(
              key: const Key('library_settings_folders_tile'),
              prefix: const Icon(FLucideIcons.folderSearch, size: 17),
              title: const Text('Music & Excluded Folders'),
              subtitle: Text(
                '${controller.libraryFolders.length} included • ${controller.excludedFolders.length} excluded',
              ),
              suffix: const Icon(FLucideIcons.chevronRight, size: 16),
              onPress: () =>
                  LibraryFoldersDialog.show(context, controller: controller),
            ),
            if (controller.canRescanLibrary)
              FTile(
                key: const Key('library_settings_rescan_tile'),
                prefix: const Icon(FLucideIcons.refreshCw, size: 17),
                title: const Text('Refresh Library Now'),
                subtitle: Text(
                  controller.isLibraryLoading
                      ? 'Scanning configured folders…'
                      : '${controller.libraryTracks.length} tracks indexed',
                ),
                onPress: controller.isLibraryLoading
                    ? null
                    : () => unawaited(controller.rescanLibrary()),
              ),
          ],
        ),
        const SizedBox(height: 16),
        FTileGroup(
          label: const Text('Backup & Restore'),
          children: [
            FTile(
              prefix: const Icon(FLucideIcons.archive, size: 17),
              title: const Text('Library Backup & Export'),
              subtitle: const Text('Export or restore .mplaybackup archive'),
              suffix: const Icon(FLucideIcons.chevronRight, size: 16),
              onPress: () => Navigator.of(context).push(
                StudioPageRoute<void>(
                  origin: StudioPageRoute.originFromContext(context),
                  builder: (_) => BackupRestoreView(controller: controller),
                ),
              ),
            ),
            FTile(
              prefix: const Icon(FLucideIcons.download, size: 17),
              title: const Text('App Updates'),
              subtitle: Text(
                controller.availableUpdate != null
                    ? 'Update available: ${controller.availableUpdate!.tagName}'
                    : 'v${controller.currentAppVersion}',
              ),
              suffix: const Icon(FLucideIcons.chevronRight, size: 16),
              onPress: () => Navigator.of(context).push(
                StudioPageRoute<void>(
                  origin: StudioPageRoute.originFromContext(context),
                  builder: (_) => UpdatesSettingsPage(controller: controller),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

/// Dedicated In-App Update checker, changelog viewer & verified installer page.
class UpdatesSettingsPage extends StatelessWidget {
  const UpdatesSettingsPage({required this.controller, super.key});

  final PlayerController controller;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([
        controller.settingsListenable,
        controller.updateStateListenable,
      ]),
      builder: (context, _) {
        final colors = context.theme.colors;
        final rel = controller.availableUpdate;
        final lastChecked = controller.lastUpdateCheckAt;
        final dlProgress = controller.updateDownloadProgress;

        return FScaffold(
          header: FHeader.nested(
            title: const Text('App Updates'),
            prefixes: [
              FHeaderAction.back(onPress: () => Navigator.of(context).pop()),
            ],
          ),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 48),
            children: [
              if (controller.isFdroidBuild)
                const FAlert(
                  key: Key('updates_fdroid_notice'),
                  icon: Icon(FLucideIcons.shieldCheck),
                  title: Text('F-Droid Build'),
                  subtitle: Text(
                    'In-app update checks and self-installers are disabled in F-Droid builds. Updates are delivered through F-Droid.',
                  ),
                )
              else ...[
                FTileGroup(
                  label: const Text('VERSION & STATUS'),
                  children: [
                    FTile(
                      prefix: const Icon(FLucideIcons.packageCheck, size: 17),
                      title: Text('Spindle v${controller.currentAppVersion}'),
                      subtitle: Text(
                        lastChecked == null
                            ? 'Never checked'
                            : 'Last checked: ${lastChecked.toLocal().toString().substring(0, 16)}',
                      ),
                      suffix: FButton(
                        key: const Key('updates_check_button'),
                        size: FButtonSizeVariant.xs,
                        mainAxisSize: MainAxisSize.min,
                        onPress: controller.isCheckingForUpdates
                            ? null
                            : () => controller.checkForUpdates(manual: true),
                        child: Text(
                          controller.isCheckingForUpdates
                              ? 'Checking…'
                              : 'Check now',
                        ),
                      ),
                    ),
                    FTile(
                      prefix: const Icon(FLucideIcons.bellRing, size: 17),
                      title: const Text('Auto-check for updates'),
                      subtitle: const Text(
                        'Checks GitHub Releases at most once every 12 hours',
                      ),
                      suffix: FSwitch(
                        key: const Key('updates_auto_check_switch'),
                        value: controller.autoCheckUpdates,
                        onChange: controller.setAutoCheckUpdates,
                      ),
                    ),
                    FTile(
                      prefix: const Icon(FLucideIcons.flaskConical, size: 17),
                      title: const Text('Include nightly & prereleases'),
                      subtitle: const Text(
                        'Receive early builds before stable tags',
                      ),
                      suffix: FSwitch(
                        key: const Key('updates_prerelease_switch'),
                        value: controller.includePrereleaseUpdates,
                        onChange: controller.setIncludePrereleaseUpdates,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                if (controller.updateErrorMessage != null) ...[
                  FAlert(
                    variant: FAlertVariant.destructive,
                    title: const Text('Update error'),
                    subtitle: Text(controller.updateErrorMessage!),
                  ),
                  const SizedBox(height: 12),
                ],
                if (rel != null)
                  FCard(
                    key: const Key('updates_available_card'),
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  'Update available: ${rel.tagName}',
                                  style: const TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                              if (rel.isPrerelease)
                                FBadge(
                                  variant: FBadgeVariant.secondary,
                                  child: const Text('PRERELEASE'),
                                ),
                            ],
                          ),
                          if (rel.assetName != null) ...[
                            const SizedBox(height: 4),
                            Text(
                              rel.assetName!,
                              style: TextStyle(
                                fontSize: 12,
                                color: colors.mutedForeground,
                              ),
                            ),
                          ],
                          if (rel.changelog.trim().isNotEmpty) ...[
                            const SizedBox(height: 10),
                            Text(
                              rel.changelog.trim(),
                              style: TextStyle(
                                fontSize: 13,
                                color: colors.foreground,
                                height: 1.4,
                              ),
                            ),
                          ],
                          const SizedBox(height: 14),
                          if (dlProgress != null) ...[
                            ClipRRect(
                              borderRadius: BorderRadius.circular(999),
                              child: SizedBox(
                                height: 6,
                                child: ColoredBox(
                                  color: colors.border,
                                  child: Align(
                                    alignment: Alignment.centerLeft,
                                    child: FractionallySizedBox(
                                      widthFactor: dlProgress.clamp(0.0, 1.0),
                                      child: ColoredBox(
                                        color: colors.primary,
                                        child: const SizedBox.expand(),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              'Downloading… ${(dlProgress * 100).round()}%',
                              style: TextStyle(
                                fontSize: 12,
                                color: colors.mutedForeground,
                              ),
                            ),
                          ] else
                            FButton(
                              key: const Key('updates_install_button'),
                              onPress: rel.assetUrl == null
                                  ? null
                                  : () => controller.installAvailableUpdate(),
                              child: const Text('Download & Install'),
                            ),
                        ],
                      ),
                    ),
                  )
                else
                  FCard(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Text(
                        'You are on the latest version.',
                        style: TextStyle(
                          fontSize: 13,
                          color: colors.mutedForeground,
                        ),
                      ),
                    ),
                  ),
              ],
            ],
          ),
        );
      },
    );
  }
}

/// Dedicated Sources, Plugins & Scrobbling sub-page.
class SourcesSettingsPage extends StatelessWidget {
  const SourcesSettingsPage({required this.controller, super.key});

  final PlayerController controller;

  @override
  Widget build(BuildContext context) {
    final plugins = controller.plugins;
    return SettingsSubpageScaffold(
      controller: controller,
      title: 'Sources & Plugins',
      subtitle: 'Streaming providers, Smart Replace failover, and scrobbling',
      children: [
        FTileGroup(
          label: const Text('Online Sources & Failover'),
          children: [
            FTile(
              prefix: const Icon(FLucideIcons.shieldCheck, size: 17),
              title: const Text('Automatic fallback (Smart Replace)'),
              subtitle: const Text(
                'Automatically try another source when a stream expires or fails',
              ),
              suffix: FSwitch(
                value: controller.smartReplaceEnabled,
                onChange: controller.toggleSmartReplace,
              ),
            ),
            for (final entry in plugins)
              FTile(
                prefix: const Icon(FLucideIcons.plug, size: 17),
                title: Text(entry.manifest.name),
                subtitle: Text('v${entry.manifest.version}'),
                suffix: FSwitch(
                  value: entry.enabled,
                  onChange: (val) =>
                      controller.togglePlugin(entry.manifest.id, val),
                ),
              ),
          ],
        ),
      ],
    );
  }
}

/// Dedicated On-Device AI & Layout sub-page.
class AiLayoutSettingsPage extends StatelessWidget {
  const AiLayoutSettingsPage({required this.controller, super.key});

  final PlayerController controller;

  @override
  Widget build(BuildContext context) {
    return SettingsSubpageScaffold(
      controller: controller,
      title: 'On-Device AI & Layout',
      subtitle: 'Local recommendation telemetry and home/library sections',
      children: [
        FTileGroup(
          label: const Text('Intelligence'),
          children: [
            FTile(
              prefix: const Icon(FLucideIcons.sparkles, size: 17),
              title: const Text('On-device sonic ranker'),
              subtitle: Text(
                '${controller.trainedAiEvents} local interactions learned (${controller.aiEmbeddingModelLabel})',
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        FTileGroup(
          label: const Text('Screen Customization'),
          children: [
            FTile(
              prefix: const Icon(FLucideIcons.layoutDashboard, size: 17),
              title: const Text('Customize Home sections'),
              suffix: const Icon(FLucideIcons.chevronRight, size: 16),
              onPress: () => LayoutEditorSheet.show(
                context: context,
                controller: controller,
                screenId: 'home',
                title: 'Customize Home',
              ),
            ),
            FTile(
              prefix: const Icon(FLucideIcons.library, size: 17),
              title: const Text('Customize Library sections'),
              suffix: const Icon(FLucideIcons.chevronRight, size: 16),
              onPress: () => LayoutEditorSheet.show(
                context: context,
                controller: controller,
                screenId: 'library',
                title: 'Customize Library',
              ),
            ),
          ],
        ),
      ],
    );
  }
}
