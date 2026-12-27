import 'package:core_domain/core_domain.dart';
import 'package:material_ui/material_ui.dart' show MaterialPageRoute;
import 'package:flutter/widgets.dart';
import 'package:forui/forui.dart';

import 'package:app_ui/src/player_controller.dart';
import 'package:app_ui/src/plugins/capability_labels.dart';
import 'package:app_ui/src/screens/about_view.dart';
import 'package:app_ui/src/screens/backup_restore_view.dart';
import 'package:app_ui/src/screens/cache_management_view.dart';
import 'package:app_ui/src/screens/discord_login_dialog.dart';
import 'package:app_ui/src/screens/duplicate_review_view.dart';
import 'package:app_ui/src/screens/fix_tags_review_view.dart';
import 'package:app_ui/src/screens/login_dialog.dart';
import 'package:app_ui/src/screens/privacy_dashboard_view.dart';
import 'package:app_ui/src/screens/settings_subpages.dart';
import 'package:app_ui/src/screens/smart_playlists_view.dart';
import 'package:app_ui/src/theme/studio_dark_theme.dart';
import 'package:app_ui/src/widgets/device_connect_sheet.dart';
import 'package:app_ui/src/widgets/eq_panel.dart';
import 'package:app_ui/src/widgets/glass_surface.dart';
import 'package:app_ui/src/widgets/layout_editor_sheet.dart';
import 'package:app_ui/src/widgets/library_folders_dialog.dart';
import 'package:app_ui/src/widgets/studio_mood_painter.dart';
import 'package:app_ui/src/widgets/studio_page_route.dart';

class SettingsView extends StatefulWidget {
  const SettingsView({
    required this.controller,
    this.onOpenPlugins,
    this.useHubLayout = false,
    super.key,
  });

  final PlayerController controller;
  final VoidCallback? onOpenPlugins;
  final bool useHubLayout;

  @override
  State<SettingsView> createState() => _SettingsViewState();
}

class _SettingsViewState extends State<SettingsView> {
  static const _speeds = <double>[0.75, 1.0, 1.25, 1.5];
  static const _crossfadeSeconds = <int>[0, 2, 5, 8, 12];
  static const _outputDevices = <({String? id, String label})>[
    (id: null, label: 'Auto'),
    (id: 'usb_dac', label: 'USB DAC'),
    (id: 'bluetooth', label: 'Bluetooth'),
    (id: 'speaker', label: 'Speaker'),
  ];
  final _subsonicUrlController = TextEditingController();
  final _subsonicUserController = TextEditingController();
  final _subsonicTokenController = TextEditingController();
  final _subsonicSaltController = TextEditingController();
  bool _showSubsonicForm = false;
  bool _parametricEqMode = false;
  int _parametricEqBand = 0;
  bool _showAdvancedReplayGain = false;
  final _searchController = TextEditingController();
  String _searchQuery = '';

  PlayerController get controller => widget.controller;

  bool _matchesSection(String keywords) {
    final q = _searchQuery.trim().toLowerCase();
    if (q.isEmpty) return true;
    return keywords.toLowerCase().contains(q);
  }

  bool _matchesTile(String keywords) {
    final q = _searchQuery.trim().toLowerCase();
    if (q.isEmpty) return true;
    return keywords.toLowerCase().contains(q);
  }

  @override
  void dispose() {
    _subsonicUrlController.dispose();
    _subsonicUserController.dispose();
    _subsonicTokenController.dispose();
    _subsonicSaltController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final dsp = controller.dspProfile;
        final colors = context.theme.colors;
        final accent = controller.activeAccentColor(colors.primary);

        if (widget.useHubLayout) {
          return _buildHubView(context, colors, accent);
        }

        return Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1280),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(24, 12, 24, 96),
              children: [
                GlassSurface(
                  key: const Key('settings_hero_banner'),
                  borderRadius: BorderRadius.circular(22),
                  accentBorderColor: accent,
                  opacity: 0.78,
                  padding: const EdgeInsets.all(18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 44,
                            height: 44,
                            decoration: BoxDecoration(
                              color: accent.withValues(alpha: 0.16),
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: accent.withValues(alpha: 0.35),
                              ),
                            ),
                            child: Icon(
                              FLucideIcons.slidersHorizontal,
                              color: accent,
                              size: 20,
                            ),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Audio Studio & Intelligence',
                                  style: TextStyle(
                                    fontSize: 18,
                                    fontWeight: FontWeight.w800,
                                    color: colors.foreground,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  'Customize DSP, appearance, sources, and inspect your on-device AI.',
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
                      const SizedBox(height: 14),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          FBadge(
                            variant: FBadgeVariant.secondary,
                            child: Text(controller.themePreset.label),
                          ),
                          FBadge(
                            variant: FBadgeVariant.outline,
                            child: Text(
                              'EQ: ${controller.selectedPreset?.label ?? 'Custom'}',
                            ),
                          ),
                          FBadge(
                            variant: FBadgeVariant.outline,
                            child: Text(
                              'AI: ${controller.trainedAiEvents} events learned',
                            ),
                          ),
                          FButton(
                            key: const Key('settings_personalize_button'),
                            size: FButtonSizeVariant.xs,
                            mainAxisSize: MainAxisSize.min,
                            variant: FButtonVariant.outline,
                            prefix: Container(
                              width: 10,
                              height: 10,
                              decoration: BoxDecoration(
                                color: accent,
                                shape: BoxShape.circle,
                              ),
                            ),
                            onPress: () => _showPersonalizationSheet(context),
                            child: const Text('Personalize'),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: FTextField(
                    key: const Key('settings_search_field'),
                    control: FTextFieldControl.managed(
                      controller: _searchController,
                      onChange: (value) =>
                          setState(() => _searchQuery = value.text),
                    ),
                    hint: 'Search settings',
                    prefixBuilder: (context, style, variants) =>
                        FTextField.prefixIconBuilder(
                          context,
                          style,
                          variants,
                          const Icon(FLucideIcons.search),
                        ),
                  ),
                ),

                if (_matchesSection(
                  'playback dsp audio engine libmpv loudness normalization replaygain limiter speed pitch crossfade bit-perfect gapless output device',
                ))
                  FTileGroup(
                    label: const Text('Playback & DSP'),
                    children: [
                      if (_matchesTile(
                        'audio engine libmpv mpv_audio_kit lgpl driver sample rate',
                      ))
                        FTile(
                          key: const Key('settings_audio_backend_card'),
                          prefix: const Icon(FLucideIcons.cpu, size: 17),
                          title: const Text('Audio engine'),
                          subtitle: Text(
                            '${controller.audioBackendName} • Driver: ${controller.audioDriverName} • '
                            '${((controller.currentTrack?.sampleRate ?? 48000) / 1000).toStringAsFixed((controller.currentTrack?.sampleRate ?? 48000) % 1000 == 0 ? 0 : 1)} kHz\n'
                            'Dynamically linked libmpv (LGPL-2.1+/3.0+).',
                          ),
                          details: FBadge(
                            variant: dsp.bitPerfect
                                ? FBadgeVariant.primary
                                : FBadgeVariant.secondary,
                            child: Text(
                              dsp.bitPerfect ? 'BIT-PERFECT' : 'Active',
                            ),
                          ),
                        ),
                      if (_matchesTile(
                        'loudness normalization EBU R128 LUFS target',
                      ))
                        FTile(
                          prefix: const Icon(FLucideIcons.volume2, size: 17),
                          title: const Text('EBU R128 loudness normalization'),
                          subtitle: Text(
                            dsp.bitPerfect
                                ? 'Bit-perfect is on, so processing is bypassed.'
                                : 'Target -16 LUFS across tracks',
                          ),
                          suffix: FSwitch(
                            key: const Key('loudness_switch'),
                            value: dsp.loudnessNormalization,
                            onChange: dsp.bitPerfect
                                ? null
                                : controller.setLoudnessNormalization,
                          ),
                        ),
                      if (_matchesTile(
                        'replaygain gain mode album track smart normal consistent loudness',
                      ))
                        FTile(
                          prefix: const Icon(FLucideIcons.disc, size: 17),
                          title: const Text('ReplayGain mode'),
                          subtitle: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Choose Normal or Consistent loudness, or open Advanced modes',
                              ),
                              const SizedBox(height: 8),
                              Wrap(
                                spacing: 6,
                                runSpacing: 6,
                                children: [
                                  FButton(
                                    key: const Key('replaygain_simple_normal'),
                                    size: FButtonSizeVariant.xs,
                                    mainAxisSize: MainAxisSize.min,
                                    variant:
                                        dsp.replayGainMode == ReplayGainMode.off
                                        ? FButtonVariant.primary
                                        : FButtonVariant.outline,
                                    onPress: () => controller.setReplayGainMode(
                                      ReplayGainMode.off,
                                    ),
                                    child: const Text('Normal'),
                                  ),
                                  FButton(
                                    key: const Key(
                                      'replaygain_simple_consistent',
                                    ),
                                    size: FButtonSizeVariant.xs,
                                    mainAxisSize: MainAxisSize.min,
                                    variant:
                                        dsp.replayGainMode != ReplayGainMode.off
                                        ? FButtonVariant.primary
                                        : FButtonVariant.outline,
                                    onPress: () => controller.setReplayGainMode(
                                      ReplayGainMode.smart,
                                    ),
                                    child: const Text('Consistent loudness'),
                                  ),
                                  FButton(
                                    key: const Key(
                                      'replaygain_advanced_toggle',
                                    ),
                                    size: FButtonSizeVariant.xs,
                                    mainAxisSize: MainAxisSize.min,
                                    variant: _showAdvancedReplayGain
                                        ? FButtonVariant.secondary
                                        : FButtonVariant.ghost,
                                    onPress: () => setState(
                                      () => _showAdvancedReplayGain =
                                          !_showAdvancedReplayGain,
                                    ),
                                    child: const Text('Advanced'),
                                  ),
                                ],
                              ),
                              if (_showAdvancedReplayGain) ...[
                                const SizedBox(height: 8),
                                Wrap(
                                  spacing: 6,
                                  runSpacing: 6,
                                  children: [
                                    for (final mode in ReplayGainMode.values)
                                      FButton(
                                        key: Key('replaygain_${mode.name}'),
                                        size: FButtonSizeVariant.xs,
                                        mainAxisSize: MainAxisSize.min,
                                        variant: dsp.replayGainMode == mode
                                            ? FButtonVariant.primary
                                            : FButtonVariant.outline,
                                        onPress: () =>
                                            controller.setReplayGainMode(mode),
                                        child: Text(
                                          mode.name[0].toUpperCase() +
                                              mode.name.substring(1),
                                        ),
                                      ),
                                  ],
                                ),
                              ],
                            ],
                          ),
                        ),
                      if (_matchesTile(
                        'limiter anti-clipping dBFS protect output',
                      ))
                        FTile(
                          prefix: const Icon(
                            FLucideIcons.shieldCheck,
                            size: 17,
                          ),
                          title: const Text('Anti-clipping limiter'),
                          subtitle: Text(
                            dsp.bitPerfect
                                ? 'Bit-perfect is on, so processing is bypassed.'
                                : 'Protect output at -0.5 dBFS',
                          ),
                          suffix: FSwitch(
                            key: const Key('limiter_switch'),
                            value: dsp.limiter,
                            onChange: dsp.bitPerfect
                                ? null
                                : controller.setLimiter,
                          ),
                        ),
                      if (_matchesTile('playback speed pitch scaletempo rate'))
                        FTile(
                          prefix: const Icon(FLucideIcons.gauge, size: 17),
                          title: const Text('Playback speed'),
                          subtitle: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                dsp.bitPerfect
                                    ? 'Bit-perfect is on, so processing is bypassed.'
                                    : 'Pitch-preserved scaletempo2',
                              ),
                              const SizedBox(height: 8),
                              Wrap(
                                spacing: 6,
                                runSpacing: 6,
                                children: [
                                  for (final speed in _speeds)
                                    FButton(
                                      size: FButtonSizeVariant.xs,
                                      mainAxisSize: MainAxisSize.min,
                                      variant:
                                          (dsp.playbackSpeed - speed).abs() <
                                              0.01
                                          ? FButtonVariant.primary
                                          : FButtonVariant.outline,
                                      onPress: dsp.bitPerfect
                                          ? null
                                          : () => controller.setPlaybackSpeed(
                                              speed,
                                            ),
                                      child: Text('${speed}x'),
                                    ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      if (_matchesTile(
                        'gapless crossfade duration smooth overlap between tracks',
                      ))
                        FTile(
                          prefix: const Icon(FLucideIcons.waves, size: 17),
                          title: Text(
                            dsp.crossfade == Duration.zero
                                ? 'Gapless playback'
                                : 'Crossfade (${dsp.crossfade.inSeconds}s)',
                          ),
                          subtitle: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                dsp.crossfade == Duration.zero
                                    ? 'Gapless (zero-fade transition active)'
                                    : 'Crossfade (${dsp.crossfade.inSeconds}s overlap)',
                              ),
                              const SizedBox(height: 8),
                              Wrap(
                                spacing: 6,
                                runSpacing: 6,
                                children: [
                                  FButton(
                                    key: const Key('playback_mode_gapless'),
                                    size: FButtonSizeVariant.xs,
                                    mainAxisSize: MainAxisSize.min,
                                    variant: dsp.crossfade == Duration.zero
                                        ? FButtonVariant.primary
                                        : FButtonVariant.outline,
                                    onPress: () =>
                                        controller.setCrossfade(Duration.zero),
                                    child: const Text('Gapless'),
                                  ),
                                  FButton(
                                    key: const Key('playback_mode_crossfade'),
                                    size: FButtonSizeVariant.xs,
                                    mainAxisSize: MainAxisSize.min,
                                    variant: dsp.crossfade > Duration.zero
                                        ? FButtonVariant.primary
                                        : FButtonVariant.outline,
                                    onPress: () {
                                      if (dsp.crossfade == Duration.zero) {
                                        controller.setCrossfade(
                                          const Duration(seconds: 2),
                                        );
                                      }
                                    },
                                    child: const Text('Crossfade'),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              Wrap(
                                spacing: 6,
                                runSpacing: 6,
                                children: [
                                  for (final seconds in _crossfadeSeconds)
                                    FButton(
                                      key: Key('crossfade_${seconds}s'),
                                      size: FButtonSizeVariant.xs,
                                      mainAxisSize: MainAxisSize.min,
                                      variant:
                                          dsp.crossfade.inSeconds == seconds
                                          ? FButtonVariant.primary
                                          : FButtonVariant.outline,
                                      onPress: () => controller.setCrossfade(
                                        Duration(seconds: seconds),
                                      ),
                                      child: Text(
                                        seconds == 0 ? 'Off' : '${seconds}s',
                                      ),
                                    ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      if (_matchesTile(
                        'audio output device USB Bluetooth speaker auto',
                      ))
                        FTile(
                          prefix: const Icon(FLucideIcons.headphones, size: 17),
                          title: const Text('Audio output device'),
                          subtitle: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Automatically recalls per-device EQ profiles',
                              ),
                              const SizedBox(height: 8),
                              Wrap(
                                spacing: 6,
                                runSpacing: 6,
                                children: [
                                  for (final device in _outputDevices)
                                    FButton(
                                      key: Key(
                                        'output_device_${device.id ?? 'auto'}',
                                      ),
                                      size: FButtonSizeVariant.xs,
                                      mainAxisSize: MainAxisSize.min,
                                      variant:
                                          controller.audioOutputDevice ==
                                              device.id
                                          ? FButtonVariant.primary
                                          : FButtonVariant.outline,
                                      onPress: () => controller
                                          .setAudioOutputDevice(device.id),
                                      child: Text(device.label),
                                    ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      FTile(
                        key: const Key('device_connect_tile'),
                        prefix: const Icon(FLucideIcons.slashSquare, size: 17),
                        title: const Text('Device Connect'),
                        subtitle: const Text(
                          'Select the audio output device and view the active '
                          'backend and driver.',
                        ),
                        onPress: () =>
                            DeviceConnectSheet.show(context, controller),
                      ),
                      if (_matchesTile(
                        'bit perfect bit-perfect passthrough silence trimmer audiophile DSP',
                      ))
                        FTile(
                          prefix: const Icon(FLucideIcons.zap, size: 17),
                          title: const Text('Audiophile DSP Modes'),
                          subtitle: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Bit-Perfect passthrough bypasses EQ & resampling',
                              ),
                              const SizedBox(height: 8),
                              Wrap(
                                spacing: 6,
                                runSpacing: 6,
                                children: [
                                  FButton(
                                    key: const Key('bit_perfect_pill'),
                                    size: FButtonSizeVariant.xs,
                                    mainAxisSize: MainAxisSize.min,
                                    variant: dsp.bitPerfect
                                        ? FButtonVariant.primary
                                        : FButtonVariant.outline,
                                    onPress: controller.isBitPerfectSupported
                                        ? () => controller.setBitPerfect(
                                            !dsp.bitPerfect,
                                          )
                                        : null,
                                    child: const Text('BIT-PERFECT'),
                                  ),
                                  FButton(
                                    key: const Key('silence_trimmer_pill'),
                                    size: FButtonSizeVariant.xs,
                                    mainAxisSize: MainAxisSize.min,
                                    variant: dsp.silenceTrimmer
                                        ? FButtonVariant.primary
                                        : FButtonVariant.outline,
                                    onPress: dsp.bitPerfect
                                        ? null
                                        : () => controller.setSilenceTrimmer(
                                            !dsp.silenceTrimmer,
                                          ),
                                    child: const Text('Silence Trimmer'),
                                  ),
                                ],
                              ),
                              if (!controller.isBitPerfectSupported) ...[
                                const SizedBox(height: 6),
                                Text(
                                  "This output doesn't support bit-perfect.",
                                  key: const Key(
                                    'bit_perfect_unsupported_notice',
                                  ),
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: colors.mutedForeground,
                                  ),
                                ),
                              ] else if (dsp.bitPerfect) ...[
                                const SizedBox(height: 6),
                                Text(
                                  'Bit-perfect is on, so processing is bypassed.',
                                  key: const Key('bit_perfect_bypass_notice'),
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: colors.primary,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                    ],
                  ),
                if (_matchesSection(
                  'appearance privacy theme style lite mode motion animated background spectrum breathing artwork online artwork lyrics',
                )) ...[
                  const SizedBox(height: 20),
                  FTileGroup(
                    label: const Text('Appearance & Privacy'),
                    children: [
                      if (_matchesTile(
                        'theme style preset metrolist walkman retro',
                      ))
                        FTile(
                          prefix: const Icon(FLucideIcons.palette, size: 17),
                          title: const Text('Theme style'),
                          subtitle: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Switch between Metrolist Dark & Walkman Retro',
                              ),
                              const SizedBox(height: 8),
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
                                      onPress: () =>
                                          controller.setThemePreset(preset),
                                      child: Text(preset.label),
                                    ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      if (_matchesTile('dynamic track accent chameleon color'))
                        FTile(
                          prefix: const Icon(FLucideIcons.palette, size: 17),
                          title: const Text('Dynamic Track Accent'),
                          subtitle: Text(
                            'Chameleon mode matches app accent to the playing track',
                          ),
                          suffix: FSwitch(
                            key: const Key('dynamic_accent_switch'),
                            value: controller.dynamicAccentEnabled,
                            onChange: controller.setDynamicAccentEnabled,
                          ),
                        ),
                      if (_matchesTile('online artwork album poster fetch'))
                        FTile(
                          prefix: const Icon(FLucideIcons.image, size: 17),
                          title: const Text(
                            'Fetch missing album posters online',
                          ),
                          subtitle: const Text(
                            'Look up artwork when embedded cover art is absent',
                          ),
                          suffix: FSwitch(
                            key: const Key('online_artwork_switch'),
                            value: controller.onlineArtworkConsent,
                            onChange: controller.setOnlineArtworkConsent,
                          ),
                        ),
                      if (_matchesTile(
                        'motion animated background backdrop blur',
                      ))
                        FTile(
                          prefix: const Icon(FLucideIcons.sparkles, size: 17),
                          title: const Text('Animated background'),
                          subtitle: const Text(
                            'Motion: ambient mesh glow behind Now Playing',
                          ),
                          suffix: FSwitch(
                            key: const Key('motion_animated_background_switch'),
                            value: controller.animatedBackgroundEnabled,
                            onChange: controller.setAnimatedBackgroundEnabled,
                          ),
                        ),
                      if (_matchesTile('motion spectrum analyzer visualizer'))
                        FTile(
                          prefix: const Icon(FLucideIcons.audioLines, size: 17),
                          title: const Text('Spectrum'),
                          subtitle: const Text(
                            'Motion: 24-band live audio spectrum visualizer',
                          ),
                          suffix: FSwitch(
                            key: const Key('motion_spectrum_switch'),
                            value: controller.spectrumEnabled,
                            onChange: controller.setSpectrumEnabled,
                          ),
                        ),
                      if (_matchesTile('motion breathing artwork scale'))
                        FTile(
                          prefix: const Icon(FLucideIcons.disc3, size: 17),
                          title: const Text('Breathing artwork'),
                          subtitle: const Text(
                            'Motion: subtle cover art pulse while playing',
                          ),
                          suffix: FSwitch(
                            key: const Key('motion_breathing_artwork_switch'),
                            value: controller.breathingArtworkEnabled,
                            onChange: controller.setBreathingArtworkEnabled,
                          ),
                        ),
                      if (_matchesTile('motion reduce animations disable'))
                        FTile(
                          prefix: const Icon(FLucideIcons.eyeOff, size: 17),
                          title: const Text('Reduce motion'),
                          subtitle: const Text(
                            'Disable background, spectrum, breathing, and page transitions',
                          ),
                          suffix: FSwitch(
                            key: const Key('motion_reduce_motion_switch'),
                            value: controller.reduceMotion,
                            onChange: controller.setReduceMotion,
                          ),
                        ),
                      if (_matchesTile(
                        'privacy dashboard network offline data',
                      ))
                        FTile(
                          key: const Key('settings_privacy_dashboard_tile'),
                          prefix: const Icon(
                            FLucideIcons.shieldCheck,
                            size: 17,
                          ),
                          title: const Text('Privacy Dashboard'),
                          subtitle: const Text(
                            'See active network features and turn them off in one tap',
                          ),
                          suffix: const Icon(
                            FLucideIcons.chevronRight,
                            size: 16,
                          ),
                          onPress: () => Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) =>
                                  PrivacyDashboardView(controller: controller),
                            ),
                          ),
                        ),
                    ],
                  ),
                ],
                if (_matchesSection(
                  'on-device ai transparency model yamnet linucb events reset',
                )) ...[
                  const SizedBox(height: 20),
                  FTileGroup(
                    label: const Text('On-Device AI & Transparency'),
                    children: [
                      if (_matchesTile(
                        'AI audio tagging embeddings tract-onnx',
                      ))
                        FTile(
                          prefix: Icon(
                            FLucideIcons.sparkles,
                            size: 17,
                            color: accent,
                          ),
                          title: const Text('Audio Tagging & Embeddings'),
                          subtitle: Text(controller.aiEmbeddingModelLabel),
                          details: FBadge(
                            variant: FBadgeVariant.secondary,
                            child: const Text('tract-onnx'),
                          ),
                        ),
                      if (_matchesTile(
                        'AI personalization radio ranker taste profile',
                      ))
                        FTile(
                          prefix: const Icon(FLucideIcons.brain, size: 17),
                          title: const Text('Personalization & Radio Ranker'),
                          subtitle: Text(controller.aiPersonalizerLabel),
                          details: FBadge(
                            variant: FBadgeVariant.outline,
                            child: const Text('100% Offline'),
                          ),
                        ),
                      if (_matchesTile(
                        'auto queue AI radio automatically append',
                      ))
                        FTile(
                          prefix: const Icon(FLucideIcons.radio, size: 17),
                          title: const Text('Auto-Queue AI Radio'),
                          subtitle: const Text(
                            'Automatically append matching songs as your queue finishes',
                          ),
                          suffix: FSwitch(
                            key: const Key('auto_queue_switch'),
                            value: controller.autoQueueEnabled,
                            onChange: controller.setAutoQueueEnabled,
                          ),
                        ),
                      if (_matchesTile(
                        'learned taste profile AI events SQLite',
                      ))
                        FTile(
                          prefix: const Icon(FLucideIcons.activity, size: 17),
                          title: const Text('Learned Taste Profile'),
                          subtitle: Text(
                            '${controller.trainedAiEvents} playback & skip interactions stored locally in SQLite',
                          ),
                          suffix: FButton(
                            key: const Key('reset_ai_taste_button'),
                            size: FButtonSizeVariant.xs,
                            mainAxisSize: MainAxisSize.min,
                            variant: FButtonVariant.outline,
                            onPress: controller.resetAiTaste,
                            child: const Text('Reset Taste'),
                          ),
                        ),
                      if (_matchesTile(
                        'open source stack libmpv symphonia tract-onnx Drift FTS5 license',
                      ))
                        FTile(
                          prefix: const Icon(FLucideIcons.fileCode2, size: 17),
                          title: const Text('Open-Source Audio & ML Stack'),
                          subtitle: const Text(
                            'libmpv (LGPL-3.0+) • symphonia • tract-onnx (Apache-2.0/MIT) • Drift FTS5',
                          ),
                        ),
                    ],
                  ),
                ],
                if (_matchesSection(
                  'storage cache artwork lyrics orphan disk space',
                )) ...[
                  const SizedBox(height: 20),
                  FTileGroup(
                    label: const Text('Storage & Cache'),
                    children: [
                      if (_matchesTile(
                        'storage cache artwork lyrics orphan disk space cache management',
                      ))
                        FTile(
                          prefix: const Icon(FLucideIcons.database, size: 17),
                          title: const Text('Cache Management'),
                          subtitle: Text(
                            'Analyze storage and clear artwork, lyrics, and orphaned cache files',
                          ),
                          suffix: const Icon(
                            FLucideIcons.chevronRight,
                            size: 16,
                          ),
                          onPress: () {
                            Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => CacheManagementView(
                                  controller: widget.controller,
                                ),
                              ),
                            );
                          },
                        ),
                      if (_matchesTile('backup restore export import archive'))
                        FTile(
                          key: const Key('settings_backup_restore_tile'),
                          prefix: const Icon(
                            FLucideIcons.archiveRestore,
                            size: 17,
                          ),
                          title: const Text('Backup & Restore'),
                          subtitle: const Text(
                            'Export or restore your entire library, settings, and history as a portable backup file',
                          ),
                          suffix: const Icon(
                            FLucideIcons.chevronRight,
                            size: 16,
                          ),
                          onPress: () {
                            widget.controller.logger.info(
                              'Navigation: opened Backup & Restore',
                            );
                            Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => BackupRestoreView(
                                  controller: widget.controller,
                                ),
                              ),
                            );
                          },
                        ),
                    ],
                  ),
                ],
                if (widget.onOpenPlugins != null &&
                    _matchesSection('extensions manage sources plugins')) ...[
                  const SizedBox(height: 16),
                  FTileGroup(
                    label: const Text('Sources'),
                    children: [
                      if (_matchesTile('extensions plugins sources manage'))
                        FTile(
                          prefix: const Icon(FLucideIcons.blocks, size: 17),
                          title: const Text('Manage Sources & Plugins'),
                          subtitle: Text(
                            '${controller.activePluginCount} active • Configure servers, repos & automatic fallback',
                          ),
                          suffix: const Icon(
                            FLucideIcons.chevronRight,
                            size: 16,
                          ),
                          onPress: widget.onOpenPlugins,
                        ),
                    ],
                  ),
                ],
                if (controller.plugins.isNotEmpty &&
                    _matchesSection(
                      'sources plugins smart replace failover opensubsonic server',
                    )) ...[
                  const SizedBox(height: 20),
                  FTileGroup(
                    label: const Text('Sources & Plugins'),
                    children: [
                      if (_matchesTile(
                        'smart replace automatic fallback failover plugin',
                      ))
                        FTile(
                          prefix: const Icon(
                            FLucideIcons.wandSparkles,
                            size: 17,
                          ),
                          title: const Text('Automatic fallback'),
                          subtitle: const Text(
                            'If a source fails, try the next one in your priority order.',
                          ),
                          suffix: FSwitch(
                            key: const Key('smart_replace_switch'),
                            value: controller.smartReplaceEnabled,
                            onChange: controller.toggleSmartReplace,
                          ),
                        ),
                      for (final entry in controller.plugins)
                        if (_matchesTile(
                          'plugin source ${entry.manifest.id} ${entry.manifest.name} ${entry.manifest.capabilities.map((c) => c.name).join(' ')}',
                        ))
                          FTile(
                            prefix: const Icon(FLucideIcons.plug, size: 17),
                            title: Text(entry.manifest.name),
                            subtitle: Text(
                              'v${entry.manifest.version} • ${entry.manifest.capabilities.map(capabilityLabel).join(', ')}',
                            ),
                            suffix: FSwitch(
                              key: Key('plugin_switch_${entry.manifest.id}'),
                              value: entry.enabled,
                              onChange: (enabled) => controller.togglePlugin(
                                entry.manifest.id,
                                enabled,
                              ),
                            ),
                          ),
                      if (controller.onConfigureOpenSubsonic != null &&
                          _matchesTile(
                            'opensubsonic navidrome server subsonic',
                          ))
                        FTile(
                          prefix: const Icon(FLucideIcons.server, size: 17),
                          title: const Text('OpenSubsonic / Navidrome'),
                          subtitle: const Text(
                            'Connect a self-hosted Subsonic-compatible server',
                          ),
                          suffix: FButton(
                            size: FButtonSizeVariant.xs,
                            mainAxisSize: MainAxisSize.min,
                            variant: FButtonVariant.outline,
                            onPress: () => setState(
                              () => _showSubsonicForm = !_showSubsonicForm,
                            ),
                            child: Text(
                              _showSubsonicForm ? 'Hide' : 'Configure',
                            ),
                          ),
                        ),
                    ],
                  ),
                  if (_showSubsonicForm) ...[
                    const SizedBox(height: 12),
                    FCard(
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            FTextField(
                              control: FTextFieldControl.managed(
                                controller: _subsonicUrlController,
                              ),
                              hint: 'https://music.example.com',
                              label: const Text('Server URL'),
                            ),
                            const SizedBox(height: 10),
                            FTextField(
                              control: FTextFieldControl.managed(
                                controller: _subsonicUserController,
                              ),
                              hint: 'Username',
                              label: const Text('Username'),
                            ),
                            const SizedBox(height: 10),
                            FTextField(
                              control: FTextFieldControl.managed(
                                controller: _subsonicTokenController,
                              ),
                              hint: 'Subsonic auth token',
                              label: const Text('Token'),
                            ),
                            const SizedBox(height: 10),
                            FTextField(
                              control: FTextFieldControl.managed(
                                controller: _subsonicSaltController,
                              ),
                              hint: 'Salt',
                              label: const Text('Salt'),
                            ),
                            const SizedBox(height: 12),
                            FButton(
                              size: FButtonSizeVariant.sm,
                              mainAxisSize: MainAxisSize.min,
                              onPress: () async {
                                final url = _subsonicUrlController.text.trim();
                                final user = _subsonicUserController.text
                                    .trim();
                                final token = _subsonicTokenController.text
                                    .trim();
                                final salt = _subsonicSaltController.text
                                    .trim();
                                if (url.isEmpty || user.isEmpty) return;
                                await controller.configureOpenSubsonic(
                                  baseUrl: url,
                                  username: user,
                                  token: token,
                                  salt: salt,
                                );
                                if (mounted) {
                                  setState(() => _showSubsonicForm = false);
                                }
                              },
                              child: const Text('Connect Server'),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                  FTile(
                    prefix: const Icon(FLucideIcons.link, size: 17),
                    title: const Text('Connect YouTube Music'),
                    subtitle: const Text(
                      'Sign in to your YouTube Music account',
                    ),
                    onPress: () async {
                      final uri = await LoginDialog.show(
                        context,
                        Uri.parse(
                          'https://accounts.youtube.com/o/oauth2/v2/auth',
                        ),
                      );
                      if (!context.mounted) return;
                      if (uri != null) {
                        final code = uri.queryParameters['code'];
                        if (code != null) {
                          showFToast(
                            context: context,
                            title: Text('Code: $code'),
                          );
                        }
                      }
                    },
                  ),
                  FTile(
                    prefix: const Icon(FLucideIcons.link, size: 17),
                    title: const Text('Connect Discord'),
                    subtitle: const Text('Sign in to your Discord account'),
                    onPress: () async {
                      final uri = await DiscordLoginDialog.show(
                        context,
                        Uri.parse('https://discord.com/api/oauth2/authorize'),
                      );
                      if (!context.mounted) return;
                      if (uri != null) {
                        final code = uri.queryParameters['code'];
                        if (code != null) {
                          showFToast(
                            context: context,
                            title: Text('Code: $code'),
                          );
                        }
                      }
                    },
                  ),
                ],
                if (_matchesSection(
                  '10-band equalizer eq preset parametric',
                )) ...[
                  const SizedBox(height: 20),
                  GlassSurface(
                    borderRadius: BorderRadius.circular(20),
                    accentBorderColor: accent,
                    opacity: 0.72,
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                '10-Band Equalizer',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w700,
                                  color: colors.foreground,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            FBadge(
                              variant: FBadgeVariant.secondary,
                              child: Text(
                                controller.selectedPreset?.label ?? 'Custom',
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        if (dsp.bitPerfect) ...[
                          Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: Text(
                              'Bit-perfect is on, so processing is bypassed.',
                              key: const Key('eq_bit_perfect_bypass_notice'),
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: colors.primary,
                              ),
                            ),
                          ),
                        ],
                        IgnorePointer(
                          ignoring: dsp.bitPerfect,
                          child: Opacity(
                            opacity: dsp.bitPerfect ? 0.45 : 1.0,
                            child: EqPanel(
                              profile: dsp,
                              selectedPreset: controller.selectedPreset,
                              onSelectPreset: (preset) {
                                controller.logger.info(
                                  'EQ: preset "${preset.label}"',
                                );
                                controller.applyEqPreset(preset);
                              },
                              onBandChanged: (index, gainDb) {
                                controller.logger.info(
                                  'EQ: band $index = ${gainDb.toStringAsFixed(1)} dB',
                                );
                                controller.setEqBandGain(index, gainDb);
                              },
                              onFrequencyChanged: (index, freq) {
                                controller.logger.info(
                                  'EQ: band $index freq ${freq.toStringAsFixed(1)} Hz',
                                );
                                controller.setEqBandFrequency(index, freq);
                              },
                              onQChanged: (index, q) {
                                controller.logger.info(
                                  'EQ: band $index Q ${q.toStringAsFixed(2)}',
                                );
                                controller.setEqBandQ(index, q);
                              },
                              onReset: () {
                                controller.logger.info('EQ: reset');
                                controller.applyEqPreset(EqPreset.flat);
                              },
                              parametricMode: _parametricEqMode,
                              selectedParametricBand: _parametricEqBand,
                              onParametricModeChanged: (v) =>
                                  setState(() => _parametricEqMode = v),
                              onParametricBandChanged: (v) =>
                                  setState(() => _parametricEqBand = v),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                if (_matchesSection(
                  'home library layout sections customize',
                )) ...[
                  const SizedBox(height: 20),
                  FTileGroup(
                    label: const Text('Home and Library layout'),
                    children: [
                      if (widget.controller.canManageLibraryFolders)
                        FTile(
                          key: const Key('settings_library_folders_tile'),
                          prefix: const Icon(
                            FLucideIcons.folderSearch,
                            size: 17,
                          ),
                          title: const Text('Music folders'),
                          subtitle: Text(
                            widget.controller.libraryFolders.isEmpty
                                ? 'Choose local folders to scan and watch'
                                : '${widget.controller.libraryFolders.length} folder${widget.controller.libraryFolders.length == 1 ? '' : 's'} configured',
                          ),
                          suffix: const Icon(
                            FLucideIcons.chevronRight,
                            size: 16,
                          ),
                          onPress: () => LibraryFoldersDialog.show(
                            context,
                            controller: widget.controller,
                          ),
                        ),
                      FTile(
                        key: const Key('settings_home_layout_tile'),
                        prefix: const Icon(FLucideIcons.layoutGrid, size: 17),
                        title: const Text('Customize Home sections'),
                        subtitle: const Text(
                          'Show, hide, or reorder sections on Home',
                        ),
                        suffix: const Icon(FLucideIcons.chevronRight, size: 16),
                        onPress: () => LayoutEditorSheet.show(
                          context: context,
                          controller: widget.controller,
                          screenId: 'home',
                          title: 'Edit Home Layout',
                        ),
                      ),
                      FTile(
                        key: const Key('settings_library_layout_tile'),
                        prefix: const Icon(
                          FLucideIcons.slidersHorizontal,
                          size: 17,
                        ),
                        title: const Text('Customize Library sections'),
                        subtitle: const Text(
                          'Show, hide, or reorder tabs and sections in Library',
                        ),
                        suffix: const Icon(FLucideIcons.chevronRight, size: 16),
                        onPress: () => LayoutEditorSheet.show(
                          context: context,
                          controller: widget.controller,
                          screenId: 'library',
                          title: 'Edit Library Layout',
                        ),
                      ),
                      if (_matchesTile('smart playlists rule based playlist'))
                        FTile(
                          key: const Key('settings_smart_playlists_tile'),
                          prefix: const Icon(FLucideIcons.listMusic, size: 17),
                          title: const Text('Smart Playlists'),
                          subtitle: const Text(
                            'Create rule-based playlists that re-evaluate from your library',
                          ),
                          suffix: const Icon(
                            FLucideIcons.chevronRight,
                            size: 16,
                          ),
                          onPress: () => Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) => SmartPlaylistsView(
                                controller: widget.controller,
                                initialPlaylists:
                                    widget.controller.smartPlaylists,
                                onSave: (playlist) => widget.controller
                                    .saveSmartPlaylist(playlist),
                                onDelete: (id) =>
                                    widget.controller.deleteSmartPlaylist(id),
                                lastPlayedAt: const {},
                                skipCounts: const {},
                                addedAt: const {},
                              ),
                            ),
                          ),
                        ),
                      if (_matchesTile('fix tags review tag cleanup proposals'))
                        FTile(
                          key: const Key('settings_fix_tags_tile'),
                          prefix: const Icon(FLucideIcons.tag, size: 17),
                          title: const Text('Fix Tags Review'),
                          subtitle: const Text(
                            'Review and accept proposed tag cleanups for your library',
                          ),
                          suffix: const Icon(
                            FLucideIcons.chevronRight,
                            size: 16,
                          ),
                          onPress: () {
                            final proposals = widget.controller
                                .generateTagProposals(
                                  widget.controller.libraryTracks,
                                );
                            Navigator.of(context).push(
                              MaterialPageRoute<void>(
                                builder: (_) => FixTagsReviewView(
                                  proposals: proposals,
                                  onAcceptProposal: (proposal) {
                                    // Library-only update: no file writes.
                                    widget.controller.logger.info(
                                      'FixTags: accepted ${proposal.trackId}',
                                    );
                                  },
                                ),
                              ),
                            );
                          },
                        ),
                      if (_matchesTile(
                        'duplicate review byte identical duplicates',
                      ))
                        FTile(
                          key: const Key('settings_duplicate_review_tile'),
                          prefix: const Icon(FLucideIcons.copy, size: 17),
                          title: const Text('Duplicate Review'),
                          subtitle: const Text(
                            'Review byte-identical duplicates and hide them from the library',
                          ),
                          suffix: const Icon(
                            FLucideIcons.chevronRight,
                            size: 16,
                          ),
                          onPress: () => Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) => DuplicateReviewView(
                                groups: [],
                                onKeepOnlyTrack: (group, kept) {},
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ],
                if (_matchesSection(
                  'accounts scrobble scrobbles listenbrainz last.fm',
                )) ...[
                  const SizedBox(height: 20),
                  FTileGroup(
                    label: const Text('Accounts & Scrobbling'),
                    children: [
                      if (_matchesTile(
                        'pending scrobbles qualification 4 minutes 50%',
                      ))
                        FTile(
                          key: const Key('pending_scrobbles_tile'),
                          prefix: const Icon(FLucideIcons.radio, size: 17),
                          title: Text(
                            'Pending scrobbles: ${controller.pendingScrobbleCount}',
                          ),
                          subtitle: Text(
                            'Last submitted: ${controller.lastScrobbleSuccessAt?.toLocal().toString().split('.').first ?? 'Never'}\n'
                            'Tracks qualify after 4 minutes or 50% played.',
                          ),
                        ),
                    ],
                  ),
                ],
                if (_matchesSection(
                  'about version licenses diagnostics logs',
                )) ...[
                  const SizedBox(height: 20),
                  FTileGroup(
                    label: const Text('About'),
                    children: [
                      if (_matchesTile(
                        'about version licenses diagnostics logs',
                      ))
                        FTile(
                          key: const Key('settings_about_tile'),
                          prefix: const Icon(FLucideIcons.info, size: 17),
                          title: const Text('About'),
                          subtitle: const Text(
                            'Version, open-source licenses, diagnostics & logs',
                          ),
                          suffix: const Icon(
                            FLucideIcons.chevronRight,
                            size: 16,
                          ),
                          onPress: () {
                            widget.controller.logger.info(
                              'Navigation: opened About',
                            );
                            Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) =>
                                    AboutView(controller: widget.controller),
                              ),
                            );
                          },
                        ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildHubView(BuildContext context, FColors colors, Color accent) {
    final q = _searchQuery.trim().toLowerCase();
    final categories =
        <
          ({
            String key,
            IconData icon,
            String title,
            String subtitle,
            String keywords,
            WidgetBuilder pageBuilder,
          })
        >[
          (
            key: 'settings_hub_playback',
            icon: FLucideIcons.slidersHorizontal,
            title: 'Playback & DSP',
            subtitle:
                'Audio engine • bit-perfect, loudness, crossfade & 10-band EQ',
            keywords: 'playback dsp audio eq equalizer loudness replaygain crossfade bit-perfect speed',
            pageBuilder: (_) => PlaybackSettingsPage(controller: controller),
          ),
          (
            key: 'settings_hub_appearance',
            icon: FLucideIcons.palette,
            title: 'Appearance & Mood',
            subtitle:
                'Moodwise track theme, accent swatches, and turntable platter',
            keywords: 'appearance mood theme accent color swatch vinyl platter turntable name artwork',
            pageBuilder: (_) => AppearanceSettingsPage(controller: controller),
          ),
          (
            key: 'settings_hub_library',
            icon: FLucideIcons.folderSearch,
            title: 'Library & Folders',
            subtitle:
                '${controller.libraryFolders.length} included • ${controller.excludedFolders.length} excluded • Backup',
            keywords:
                'library folders exclude rescan refresh storage backup restore',
            pageBuilder: (_) => LibrarySettingsPage(controller: controller),
          ),
          (
            key: 'settings_hub_sources',
            icon: FLucideIcons.plug,
            title: 'Sources & Plugins',
            subtitle:
                '${controller.plugins.length} providers • Smart Replace failover',
            keywords: 'sources plugins streaming smart replace fallback',
            pageBuilder: (_) => SourcesSettingsPage(controller: controller),
          ),
          (
            key: 'settings_hub_ai_layout',
            icon: FLucideIcons.sparkles,
            title: 'On-Device AI & Layout',
            subtitle:
                '${controller.trainedAiEvents} events • Home & Library sections',
            keywords: 'ai intelligence layout home library customize',
            pageBuilder: (_) => AiLayoutSettingsPage(controller: controller),
          ),
          (
            key: 'settings_about_tile',
            icon: FLucideIcons.info,
            title: 'About & Diagnostics',
            subtitle: 'Version, open-source licenses, diagnostics & logs',
            keywords: 'about version licenses diagnostics logs',
            pageBuilder: (_) => AboutView(controller: controller),
          ),
        ];
    final visible = q.isEmpty
        ? categories
        : categories
              .where(
                (c) =>
                    c.title.toLowerCase().contains(q) ||
                    c.subtitle.toLowerCase().contains(q) ||
                    c.keywords.contains(q),
              )
              .toList(growable: false);

    return Center(
      key: const Key('settings_hub_view'),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 960),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 96),
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(20),
              child: CustomPaint(
                painter: StudioMoodWavePainter(
                  accent: accent,
                  seed: controller.currentTrack?.id.hashCode ?? 1,
                ),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(18, 18, 18, 18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Settings',
                        style: TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w800,
                          color: colors.foreground,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Focused controls organized by studio domain.',
                        style: TextStyle(
                          fontSize: 12,
                          color: colors.mutedForeground,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          FButton(
                            key: const Key('settings_personalize_button'),
                            size: FButtonSizeVariant.xs,
                            mainAxisSize: MainAxisSize.min,
                            variant: FButtonVariant.outline,
                            prefix: Container(
                              width: 10,
                              height: 10,
                              decoration: BoxDecoration(
                                color: accent,
                                shape: BoxShape.circle,
                              ),
                            ),
                            onPress: () => _showPersonalizationSheet(context),
                            child: const Text('Personalize'),
                          ),
                          FBadge(
                            variant: FBadgeVariant.secondary,
                            child: Text(controller.themePreset.label),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 12),
            FTextField(
              key: const Key('settings_search_field'),
              control: FTextFieldControl.managed(
                controller: _searchController,
                onChange: (value) => setState(() => _searchQuery = value.text),
              ),
              hint: 'Search settings categories...',
              prefixBuilder: (context, style, variants) =>
                  FTextField.prefixIconBuilder(
                    context,
                    style,
                    variants,
                    const Icon(FLucideIcons.search),
                  ),
            ),
            const SizedBox(height: 16),
            FTileGroup(
              children: [
                for (final item in visible)
                  FTile(
                    key: Key(item.key),
                    prefix: Icon(item.icon, size: 18, color: accent),
                    title: Text(item.title),
                    subtitle: Text(item.subtitle),
                    suffix: item.key == 'settings_hub_playback'
                        ? Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              FBadge(
                                variant: FBadgeVariant.secondary,
                                child: const Text('Audio engine'),
                              ),
                              const SizedBox(width: 6),
                              const Icon(FLucideIcons.chevronRight, size: 16),
                            ],
                          )
                        : const Icon(FLucideIcons.chevronRight, size: 16),
                    onPress: () => Navigator.of(context)
                        .push(StudioPageRoute<void>(builder: item.pageBuilder)),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showPersonalizationSheet(BuildContext context) {
    final controller = widget.controller;
    return showFSheet<void>(
      context: context,
      side: FLayout.btt,
      mainAxisMaxRatio: 0.78,
      builder: (sheetCtx) => ListenableBuilder(
        listenable: controller,
        builder: (context, _) {
          final colors = context.theme.colors;
          final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
          return GlassSurface(
            key: const Key('settings_personalization_sheet'),
            borderRadius: BorderRadius.circular(18),
            opacity: 0.96,
            padding: EdgeInsets.fromLTRB(20, 18, 20, 20 + bottomInset),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      const Icon(FLucideIcons.sparkles, size: 18),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'Personalize Studio',
                          style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w800,
                            color: colors.foreground,
                          ),
                        ),
                      ),
                      FButton(
                        size: FButtonSizeVariant.xs,
                        mainAxisSize: MainAxisSize.min,
                        variant: FButtonVariant.ghost,
                        onPress: () => Navigator.of(sheetCtx).pop(),
                        child: const Text('Done'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'Accent color',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: colors.mutedForeground,
                    ),
                  ),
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
                              width: 30,
                              height: 30,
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
                  const SizedBox(height: 16),
                  Text(
                    'Turntable platter finish',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: colors.mutedForeground,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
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
                  const SizedBox(height: 16),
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
          );
        },
      ),
    );
  }
}
