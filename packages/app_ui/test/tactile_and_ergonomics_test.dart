import 'package:app_ui/app_ui.dart';
import 'package:app_ui/src/widgets/signal_path_graph.dart';
import 'package:app_ui/src/widgets/spectrum_analyzer.dart';
import 'package:core_domain/core_domain.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forui/forui.dart';
import 'package:material_ui/material_ui.dart' show MaterialApp;

Widget _wrap(Widget child) {
  final theme = buildStudioDarkTheme(touch: false);
  return MaterialApp(
    debugShowCheckedModeBanner: false,
    builder: (context, inner) => FTheme(data: theme, child: inner!),
    home: child,
  );
}

void main() {
  testWidgets(
    'NowPlayingView cycles Cover -> Spectrum -> Deck, renders SignalPathGraph & Queue Finish Time',
    (tester) async {
      tester.view.physicalSize = const Size(1280, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      const tracks = [
        Track(
          id: 't1',
          title: 'First Light',
          artist: 'Aurora',
          duration: Duration(minutes: 4),
          format: 'FLAC',
          sampleRate: 96000,
          bitrate: 2304,
        ),
        Track(
          id: 't2',
          title: 'Second Wave',
          artist: 'Kite Theory',
          duration: Duration(minutes: 10),
        ),
        Track(
          id: 't3',
          title: 'Third Echo',
          artist: 'Aurora',
          duration: Duration(minutes: 4, seconds: 10),
        ),
      ];

      final controller = PlayerController(
        tracks: tracks,
        libraryTracks: tracks,
      );
      addTearDown(controller.dispose);
      await controller.playTracks(tracks, startIndex: 0);

      await tester.pumpWidget(_wrap(NowPlayingView(controller: controller)));
      await tester.pumpAndSettle();

      // Cycle Cover -> Spectrum -> Deck
      expect(find.byType(SpectrumVisualizer), findsNothing);
      expect(find.byType(RetroDeckWidget), findsNothing);

      await tester.tap(find.byKey(const Key('artwork_visualizer_toggle')));
      await tester.pump(const Duration(milliseconds: 350));
      await tester.pumpAndSettle();
      expect(find.byType(SpectrumVisualizer), findsOneWidget);

      await tester.tap(find.byKey(const Key('artwork_visualizer_toggle')));
      await tester.pump(const Duration(milliseconds: 350));
      await tester.pumpAndSettle();
      expect(find.byType(RetroDeckWidget), findsOneWidget);

      // X-Ray sheet shows SignalPathGraph
      await tester.tap(find.byKey(const Key('xray_signal_badge')));
      await tester.pumpAndSettle();
      expect(find.byType(SignalPathGraph), findsOneWidget);
      await tester.tap(find.byKey(const Key('close_bottom_sheet')));
      await tester.pumpAndSettle();

      // Queue tab shows Finish Time header and Smooth Sequence button
      await tester.tap(find.text('Queue'));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('queue_finish_time_header')), findsOneWidget);
      expect(
        find.byKey(const Key('smooth_sequence_queue_button')),
        findsOneWidget,
      );

      await tester.tap(find.byKey(const Key('smooth_sequence_queue_button')));
      await tester.pumpAndSettle();
      // Anchor is t1 (4m); t3 (4m10s) is closer in duration than t2 (10m)
      expect(controller.queue.tracks[0].id, 't1');
      expect(controller.queue.tracks[1].id, 't3');
      expect(controller.queue.tracks[2].id, 't2');
    },
  );

  testWidgets(
    'LibraryView toggles compact density rows and scrubs AlphabetScrubRail',
    (tester) async {
      tester.view.physicalSize = const Size(900, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final tracks = [
        const Track(
          id: 'a1',
          title: 'Alpha Signal',
          artist: 'A',
          duration: Duration(minutes: 3),
          format: 'FLAC',
        ),
        const Track(
          id: 'z1',
          title: 'Zenith Pulse',
          artist: 'Z',
          duration: Duration(minutes: 4),
          format: 'MP3',
        ),
      ];
      final controller = PlayerController(
        tracks: tracks,
        libraryTracks: tracks,
      );
      addTearDown(controller.dispose);

      await tester.pumpWidget(_wrap(LibraryView(controller: controller)));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('alphabet_scrub_rail')), findsOneWidget);
      expect(find.byKey(const Key('compact_track_row_a1')), findsNothing);

      await tester.tap(find.byKey(const Key('library_density_toggle')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('compact_track_row_a1')), findsOneWidget);

      // Touch AlphabetScrubRail shows floating loupe
      final railRect = tester.getRect(
        find.byKey(const Key('alphabet_scrub_rail')),
      );
      final gesture = await tester.startGesture(railRect.center);
      await tester.pump();
      await gesture.moveBy(const Offset(0, 25));
      await tester.pump();
      expect(find.byKey(const Key('alphabet_scrub_loupe')), findsOneWidget);
      await gesture.up();
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('alphabet_scrub_loupe')), findsNothing);
    },
  );
}
