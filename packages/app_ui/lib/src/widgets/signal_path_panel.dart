import 'package:core_domain/core_domain.dart';
import 'package:flutter/widgets.dart';
import 'package:forui/forui.dart';

import 'package:app_ui/src/player_controller.dart';
import 'package:app_ui/src/widgets/signal_path_graph.dart';

/// Reusable audio signal-path panel showing Source -> Gain -> EQ -> Limiter -> Output.
///
/// Used by Now Playing's X-Ray / Info sheet on mobile and DesktopInspector's
/// Info tab on desktop.
class SignalPathPanel extends StatelessWidget {
  const SignalPathPanel({
    required this.controller,
    required this.track,
    this.footer,
    super.key,
  });

  final PlayerController controller;
  final Track track;
  final Widget? footer;

  @override
  Widget build(BuildContext context) {
    final dsp = controller.dspProfile;
    final hasEq =
        !dsp.bitPerfect && dsp.eqBands.any((b) => b.gainDb.abs() > 0.05);
    final accent = controller.activeAccentColor(context.theme.colors.primary);
    final nodes = [
      SignalPathNode(
        label: 'SOURCE',
        detail: (track.format ?? track.sourceId).toUpperCase(),
        active: true,
      ),
      SignalPathNode(
        label: 'GAIN',
        detail: dsp.bitPerfect
            ? 'Bypassed'
            : (dsp.loudnessNormalization ? 'R128' : 'Off'),
        active: !dsp.bitPerfect && dsp.loudnessNormalization,
      ),
      SignalPathNode(
        label: 'EQ',
        detail: dsp.bitPerfect
            ? 'Bypassed'
            : (hasEq ? '${dsp.eqBands.length}-Band' : 'Flat'),
        active: !dsp.bitPerfect && hasEq,
      ),
      SignalPathNode(
        label: 'LIMITER',
        detail: dsp.bitPerfect ? 'Bypassed' : (dsp.limiter ? 'Active' : 'Off'),
        active: !dsp.bitPerfect && dsp.limiter,
      ),
      SignalPathNode(
        label: 'OUTPUT',
        detail: controller.audioOutputDevice ?? 'Default',
        active: true,
      ),
    ];

    return Column(
      key: const Key('signal_path_panel'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        SignalPathGraph(nodes: nodes, accentColor: accent),
        if (footer != null) ...[
          const SizedBox(height: 12),
          footer!,
        ],
      ],
    );
  }
}
