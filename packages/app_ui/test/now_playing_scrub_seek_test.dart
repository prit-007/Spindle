import 'package:flutter/widgets.dart' hide RepeatMode;
import 'package:flutter_test/flutter_test.dart';
import 'package:forui/forui.dart';
import 'package:material_ui/material_ui.dart' show MaterialApp;

import 'package:app_ui/src/player_controller.dart';
import 'package:app_ui/src/screens/now_playing_view.dart';
import 'package:app_ui/src/theme/studio_dark_theme.dart';
import 'package:app_ui/src/widgets/waveform_seekbar.dart';

Widget _wrap(Widget child) {
  final theme = buildStudioDarkTheme(touch: true);
  return MaterialApp(
    debugShowCheckedModeBanner: false,
    builder: (context, inner) => FTheme(data: theme, child: inner!),
    home: child,
  );
}

String _formatDuration(Duration d) {
  final minutes = d.inMinutes.remainder(60).toString().padLeft(2, '0');
  final seconds = d.inSeconds.remainder(60).toString().padLeft(2, '0');
  return '$minutes:$seconds';
}

void main() {
  testWidgets('dragging the waveform seekbar seeks and updates the position', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final controller = PlayerController();
    addTearDown(controller.dispose);
    await controller.playTracks(PlayerController.demoLibrary, startIndex: 0);
    await tester.pumpWidget(_wrap(NowPlayingView(controller: controller)));
    await tester.pumpAndSettle();

    final bar = find.byType(WaveformSeekbar);
    expect(bar, findsOneWidget);

    final track = controller.currentTrack!;
    final totalMs = track.duration.inMilliseconds;
    final topLeft = tester.getTopLeft(bar);
    final size = tester.getSize(bar);
    final start = topLeft + const Offset(20, 5);
    final end = topLeft + Offset((size.width * 2 / 3).round().toDouble(), 5);
    final gesture = await tester.startGesture(start);
    await gesture.moveTo(end);
    await tester.pump(const Duration(milliseconds: 50));
    // Scrub preview pill is visible while dragging.
    expect(find.byKey(const Key('waveform_scrub_pill')), findsOneWidget);

    await gesture.up();
    await tester.pump(const Duration(milliseconds: 500));

    final posMs = controller.playback.position.inMilliseconds;
    final expectedFrac = (size.width * 2 / 3) / size.width;
    expect(posMs, closeTo(totalMs * expectedFrac, 2000));
    final barWidget = tester.widget<WaveformSeekbar>(bar);
    expect(barWidget.progress, closeTo(expectedFrac, 0.02));
    expect(
      find.text(_formatDuration(Duration(milliseconds: posMs))),
      findsOneWidget,
    );
  });
}
