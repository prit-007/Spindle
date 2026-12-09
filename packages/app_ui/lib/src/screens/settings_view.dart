import 'package:flutter/widgets.dart';
import 'package:forui/forui.dart';

import 'package:app_ui/src/player_controller.dart';
import 'package:app_ui/src/theme/studio_dark_theme.dart';
import 'package:app_ui/src/widgets/eq_panel.dart';

class SettingsView extends StatefulWidget {
  const SettingsView({required this.controller, super.key});

  final PlayerController controller;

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
        return Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: ListView(
              padding: const EdgeInsets.all(20),
              children: [
                FTileGroup(
                  label: const Text('Playback & DSP'),
                  children: [
                    FTile(
                      title: const Text('Audio engine'),
                      subtitle: const Text('libmpv via mpv_audio_kit'),
                      details: const Text('Active'),
                    ),
                    FTile(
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
                      title: const Text('Anti-clipping limiter'),
                      subtitle: const Text('Protect output at -0.5 dBFS'),
                      suffix: FSwitch(
                        key: const Key('limiter_switch'),
                        value: dsp.limiter,
                        onChange: controller.setLimiter,
                      ),
                    ),
                    FTile(
                      title: const Text('Playback speed'),
                      subtitle: const Text('Pitch-preserved scaletempo2'),
                      details: Wrap(
                        spacing: 6,
                        children: [
                          for (final speed in _speeds)
                            FButton(
                              size: FButtonSizeVariant.xs,
                              mainAxisSize: MainAxisSize.min,
                              variant: dsp.playbackSpeed == speed
                                  ? FButtonVariant.primary
                                  : FButtonVariant.outline,
                              onPress: () => controller.setPlaybackSpeed(speed),
                              child: Text('${speed}x'),
                            ),
                        ],
                      ),
                    ),
                    FTile(
                      title: const Text('Crossfade'),
                      subtitle: const Text('Smooth overlap between tracks (0s = gapless)'),
                      details: Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          for (final sec in _crossfadeSeconds)
                            FButton(
                              size: FButtonSizeVariant.xs,
                              mainAxisSize: MainAxisSize.min,
                              variant: dsp.crossfade.inSeconds == sec
                                  ? FButtonVariant.primary
                                  : FButtonVariant.outline,
                              onPress: () => controller.setCrossfade(
                                Duration(seconds: sec),
                              ),
                              child: Text('${sec}s'),
                            ),
                        ],
                      ),
                    ),
                    FTile(
                      title: const Text('Audio output device'),
                      subtitle: const Text('Target sink for libmpv playback'),
                      details: Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          for (final device in _outputDevices)
                            FButton(
                              size: FButtonSizeVariant.xs,
                              mainAxisSize: MainAxisSize.min,
                              variant: controller.audioOutputDevice == device.id
                                  ? FButtonVariant.primary
                                  : FButtonVariant.outline,
                              onPress: () =>
                                  controller.setAudioOutputDevice(device.id),
                              child: Text(device.label),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                FTileGroup(
                  label: const Text('Privacy & Online Metadata'),
                  children: [
                    FTile(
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
                    FTile(
                      title: const Text('Theme style'),
                      subtitle: const Text(
                        'Switch between Metrolist Dark & Walkman Retro',
                      ),
                      details: Wrap(
                        spacing: 6,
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
                    ),
                  ],
                ),
                if (controller.plugins.isNotEmpty) ...[
                  const SizedBox(height: 20),
                  FTileGroup(
                    label: const Text('Sources & Plugins'),
                    children: [
                      FTile(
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
                Text(
                  '10-Band Equalizer',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: context.theme.colors.mutedForeground,
                  ),
                ),
                const SizedBox(height: 8),
                EqPanel(
                  profile: dsp,
                  selectedPreset: controller.selectedPreset,
                  onSelectPreset: controller.applyEqPreset,
                  onBandChanged: controller.setEqBandGain,
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
