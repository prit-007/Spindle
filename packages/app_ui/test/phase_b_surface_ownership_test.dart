import 'package:app_ui/app_ui.dart';
import 'package:core_domain/core_domain.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

List<Track> _queueTracks(int count) => [
  for (var i = 0; i < count; i++)
    Track(
      id: 't$i',
      title: 'Song $i',
      artist: 'Artist $i',
      album: 'Album ${i % 3}',
      duration: const Duration(minutes: 3),
      uri: Uri.parse('file:///song_$i.flac'),
      format: 'flac',
      sampleRate: 48000,
    ),
];

void main() {
  testWidgets(
    'B1/B2 Mobile (<840dp): no DesktopInspector, quick Up Next sheet shows max 10 rows + Open full queue',
    (tester) async {
      tester.view.physicalSize = const Size(400, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final tracks = _queueTracks(15);
      final controller = PlayerController(
        tracks: tracks,
        libraryTracks: tracks,
      );
      addTearDown(controller.dispose);
      await controller.playTracks(tracks, startIndex: 0);

      await tester.pumpWidget(MusicPlayerApp(controller: controller));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('desktop_inspector')), findsNothing);
      expect(find.byKey(const Key('mini_player_up_next_btn')), findsOneWidget);

      await tester.tap(find.byKey(const Key('mini_player_up_next_btn')));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('quick_up_next_sheet')), findsOneWidget);
      // Max 10 upcoming rows (tracks 1..10); track 11+ must not be rendered.
      expect(find.byKey(const Key('quick_up_next_row_0')), findsOneWidget);
      await tester.scrollUntilVisible(
        find.byKey(const Key('quick_up_next_row_9')),
        200,
        scrollable: find
            .descendant(
              of: find.byKey(const Key('quick_up_next_sheet')),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      expect(find.byKey(const Key('quick_up_next_row_9')), findsOneWidget);
      expect(find.byKey(const Key('quick_up_next_row_10')), findsNothing);
      expect(find.text('Song 11'), findsNothing);

      // Must not duplicate full queue controls.
      expect(find.byKey(const Key('queue_lock_button')), findsNothing);
      expect(find.byKey(const Key('suggest_better_songs_btn')), findsNothing);
      expect(find.byKey(const Key('queue_actions_menu_btn')), findsNothing);

      // "Open full queue" closes quick sheet and opens NowPlaying full Queue.
      expect(find.byKey(const Key('quick_up_next_open_full')), findsOneWidget);
      await tester.tap(find.byKey(const Key('quick_up_next_open_full')));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('quick_up_next_sheet')), findsNothing);
      expect(find.byType(NowPlayingView), findsOneWidget);
      expect(find.byKey(const Key('queue_finish_time_header')), findsOneWidget);
      expect(find.byKey(const Key('queue_actions_menu_btn')), findsOneWidget);
    },
  );

  testWidgets(
    'B1 Desktop (>=840dp): DesktopInspector owns Lyrics, Up Next, and Info; MiniPlayer Up Next switches inspector without modal sheet',
    (tester) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final tracks = _queueTracks(12);
      final controller = PlayerController(
        tracks: tracks,
        libraryTracks: tracks,
      );
      addTearDown(controller.dispose);
      await controller.playTracks(tracks, startIndex: 0);

      await tester.pumpWidget(MusicPlayerApp(controller: controller));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('desktop_inspector')), findsOneWidget);
      expect(find.byKey(const Key('inspector_tab_lyrics')), findsOneWidget);
      expect(find.byKey(const Key('inspector_tab_queue')), findsOneWidget);
      expect(find.byKey(const Key('inspector_tab_info')), findsOneWidget);

      // Switch to Info tab -> renders SignalPathPanel.
      await tester.tap(find.byKey(const Key('inspector_tab_info')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('signal_path_panel')), findsOneWidget);

      // Tapping MiniPlayer Up Next button switches inspector to Up Next without modal sheet.
      await tester.tap(find.byKey(const Key('mini_player_up_next_btn')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('quick_up_next_sheet')), findsNothing);
      expect(find.byKey(const Key('queue_finish_time_header')), findsOneWidget);
    },
  );
}
