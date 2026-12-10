import 'package:core_domain/core_domain.dart';
import 'package:flutter/widgets.dart';
import 'package:forui/forui.dart';

import 'package:app_ui/src/player_controller.dart';
import 'package:app_ui/src/theme/studio_dark_theme.dart';
import 'package:app_ui/src/widgets/eq_panel.dart';
import 'package:app_ui/src/widgets/glass_surface.dart';

class SettingsView extends StatefulWidget {
  const SettingsView({
    required this.controller,
    this.onOpenPlugins,
    super.key,
  });

  final PlayerController controller;
  final VoidCallback? onOpenPlugins;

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

  PlayerController get controller => widget.controller;

  @override
  void dispose() {
    _subsonicUrlController.dispose();
    _subsonicUserController.dispose();
    _subsonicTokenController.dispose();
    _subsonicSaltController.dispose();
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

        return Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 780),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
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
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                FTileGroup(
                  label: const Text('Playback & DSP'),
                  children: [
                    FTile(
                      prefix: const Icon(FLucideIcons.cpu, size: 17),
                      title: const Text('Audio engine'),
                      subtitle: const Text('libmpv via mpv_audio_kit'),
                      details: FBadge(
                        variant: FBadgeVariant.secondary,
                        child: const Text('Active'),
                      ),
                    ),
                    FTile(
                      prefix: const Icon(FLucideIcons.volume2, size: 17),
                      title: const Text('EBU R128 loudness normalization'),
                      subtitle: const Text(
                        'Target -16 LUFS across tracks',
                      ),
                      suffix: FSwitch(
                        key: const Key('loudness_switch'),
                        value: dsp.loudnessNormalization,
                        onChange: controller.setLoudnessNormalization,
                      ),
                    ),
                    FTile(
                      prefix: const Icon(FLucideIcons.disc, size: 17),
                      title: const Text('ReplayGain mode'),
                      subtitle: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Smart switches between Album & Track gain automatically',
                          ),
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
                      ),
                    ),
                    FTile(
                      prefix: const Icon(FLucideIcons.shieldCheck, size: 17),
                      title: const Text('Anti-clipping limiter'),
                      subtitle: const Text('Protect output at -0.5 dBFS'),
                      suffix: FSwitch(
                        key: const Key('limiter_switch'),
                        value: dsp.limiter,
                        onChange: controller.setLimiter,
                      ),
                    ),
                    FTile(
                      prefix: const Icon(FLucideIcons.gauge, size: 17),
                      title: const Text('Playback speed'),
                      subtitle: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('Pitch-preserved scaletempo2'),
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
                                      (dsp.playbackSpeed - speed).abs() < 0.01
                                      ? FButtonVariant.primary
                                      : FButtonVariant.outline,
                                  onPress: () =>
                                      controller.setPlaybackSpeed(speed),
                                  child: Text('${speed}x'),
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    FTile(
                      prefix: const Icon(FLucideIcons.waves, size: 17),
                      title: const Text('Crossfade duration'),
                      subtitle: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('Smooth overlap between tracks'),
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
                                  variant: dsp.crossfade.inSeconds == seconds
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
                                      controller.audioOutputDevice == device.id
                                      ? FButtonVariant.primary
                                      : FButtonVariant.outline,
                                  onPress: () =>
                                      controller.setAudioOutputDevice(device.id),
                                  child: Text(device.label),
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),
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
                                onPress: () =>
                                    controller.setBitPerfect(!dsp.bitPerfect),
                                child: const Text('BIT-PERFECT'),
                              ),
                              FButton(
                                key: const Key('silence_trimmer_pill'),
                                size: FButtonSizeVariant.xs,
                                mainAxisSize: MainAxisSize.min,
                                variant: dsp.silenceTrimmer
                                    ? FButtonVariant.primary
                                    : FButtonVariant.outline,
                                onPress: () => controller.setSilenceTrimmer(
                                  !dsp.silenceTrimmer,
                                ),
                                child: const Text('Silence Trimmer'),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                FTileGroup(
                  label: const Text('Appearance & Privacy'),
                  children: [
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
                    FTile(
                      prefix: const Icon(FLucideIcons.image, size: 17),
                      title: const Text('Fetch missing album posters online'),
                      subtitle: const Text(
                        'Look up artwork when embedded cover art is absent',
                      ),
                      suffix: FSwitch(
                        key: const Key('online_artwork_switch'),
                        value: controller.onlineArtworkConsent,
                        onChange: controller.setOnlineArtworkConsent,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                FTileGroup(
                  label: const Text('On-Device AI & Transparency'),
                  children: [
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
                    FTile(
                      prefix: const Icon(FLucideIcons.brain, size: 17),
                      title: const Text('Personalization & Radio Ranker'),
                      subtitle: Text(controller.aiPersonalizerLabel),
                      details: FBadge(
                        variant: FBadgeVariant.outline,
                        child: const Text('100% Offline'),
                      ),
                    ),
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
                    FTile(
                      prefix: const Icon(FLucideIcons.fileCode2, size: 17),
                      title: const Text('Open-Source Audio & ML Stack'),
                      subtitle: const Text(
                        'libmpv (LGPL-3.0+) • symphonia • tract-onnx (Apache-2.0/MIT) • Drift FTS5',
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                FTileGroup(
                  label: const Text('Diagnostics'),
                  children: [
                    FTile(
                      prefix: const Icon(FLucideIcons.fileText, size: 17),
                      title: const Text('Activity Logs'),
                      subtitle: const Text(
                        'View every app activity and error, then export or share the logs',
                      ),
                      suffix: const Icon(FLucideIcons.chevronRight, size: 16),
                      onPress: () {
                        widget.controller.logger.info(
                          'Navigation: opened Activity Logs',
                        );
                        Navigator.of(context).pushNamed('/logs');
                      },
                    ),
                  ],
                ),
                if (widget.onOpenPlugins != null) ...[
                  const SizedBox(height: 16),
                  FTileGroup(
                    label: const Text('Extensions'),
                    children: [
                      FTile(
                        prefix: const Icon(FLucideIcons.blocks, size: 17),
                        title: const Text('Manage Sources & Plugins'),
                        subtitle: Text(
                          '${controller.activePluginCount} active • Configure servers, repos & Smart Replace',
                        ),
                        suffix: const Icon(FLucideIcons.chevronRight, size: 16),
                        onPress: widget.onOpenPlugins,
                      ),
                    ],
                  ),
                ],
                if (controller.plugins.isNotEmpty) ...[
                  const SizedBox(height: 20),
                  FTileGroup(
                    label: const Text('Sources & Plugins'),
                    children: [
                      FTile(
                        prefix: const Icon(FLucideIcons.wandSparkles, size: 17),
                        title: const Text('Smart Replace failover'),
                        subtitle: const Text(
                          'Auto-resolve failed streams from other enabled sources',
                        ),
                        suffix: FSwitch(
                          key: const Key('smart_replace_switch'),
                          value: controller.smartReplaceEnabled,
                          onChange: controller.toggleSmartReplace,
                        ),
                      ),
                      for (final entry in controller.plugins)
                        FTile(
                          prefix: const Icon(FLucideIcons.plug, size: 17),
                          title: Text(entry.manifest.name),
                          subtitle: Text(
                            'v${entry.manifest.version} • ${entry.manifest.capabilities.map((c) => c.name).join(', ')}',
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
                      if (controller.onConfigureOpenSubsonic != null)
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
                            child: Text(_showSubsonicForm ? 'Hide' : 'Configure'),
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
                                final user = _subsonicUserController.text.trim();
                                final token = _subsonicTokenController.text.trim();
                                final salt = _subsonicSaltController.text.trim();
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
                ],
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
                      EqPanel(
                        profile: dsp,
                        selectedPreset: controller.selectedPreset,
                        onSelectPreset: controller.applyEqPreset,
                        onBandChanged: controller.setEqBandGain,
                        onReset: () => controller.applyEqPreset(EqPreset.flat),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
