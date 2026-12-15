import 'package:app_ui/app_ui.dart';
import 'package:core_domain/core_domain.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:local_ai/local_ai.dart';

List<Track> _library(int count) => [
      for (var i = 0; i < count; i++)
        Track(
          id: 't$i',
          title: 'Track $i',
          artist: 'Artist ${i % 4}',
          album: 'Album ${i % 4}',
          duration: const Duration(minutes: 3),
          format: i.isEven ? 'flac' : 'mp3',
          uri: Uri.parse('file:///track_$i.${i.isEven ? 'flac' : 'mp3'}'),
        ),
    ];

void main() {
  testWidgets(
    'E5: HomeView shows small-library card below 20 tracks and shelves at 20+ tracks',
    (tester) async {
      tester.view.physicalSize = const Size(400, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final smallController = PlayerController(libraryTracks: _library(10));
      addTearDown(smallController.dispose);
      await tester.pumpWidget(
        MusicPlayerApp(
          key: const ValueKey('small'),
          controller: smallController,
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('home_small_library_card')), findsOneWidget);
      expect(find.text('JUMP BACK IN'), findsNothing);
      expect(find.text('QUICK PICKS'), findsNothing);

      final fullController = PlayerController(libraryTracks: _library(22));
      addTearDown(fullController.dispose);
      await tester.pumpWidget(
        MusicPlayerApp(
          key: const ValueKey('full'),
          controller: fullController,
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('home_small_library_card')), findsNothing);
      expect(find.text('JUMP BACK IN'), findsOneWidget);
      expect(find.text(HomeShelfReasons.jumpBackIn), findsOneWidget);
      expect(find.text('QUICK PICKS'), findsOneWidget);
      expect(find.text(HomeShelfReasons.quickPicks), findsOneWidget);
    },
  );

  testWidgets(
    'E1/E3: Mood pills stay separate from Show filter pills, and For You opens from Home header',
    (tester) async {
      tester.view.physicalSize = const Size(1280, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final controller = PlayerController(libraryTracks: _library(24));
      addTearDown(controller.dispose);
      await tester.pumpWidget(MusicPlayerApp(controller: controller));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('home_mood_row')), findsOneWidget);
      expect(find.byKey(const Key('home_show_filter_row')), findsOneWidget);

      // Tapping Mood pill updates homeMoodFilter without filtering Show/Library
      await tester.tap(find.byKey(const Key('mood_pill_focus')));
      await tester.pumpAndSettle();
      expect(controller.homeMoodFilter, MoodFilter.focus);
      expect(controller.homeShowFilter, HomeShowFilter.all);
      // MP3 tracks remain visible in Quick Picks because Mood did not filter shelves
      expect(find.text('Track 1'), findsWidgets);

      // Tapping Show pill -> Lossless reshapes shelves to FLAC only
      await tester.tap(find.byKey(const Key('show_pill_lossless')));
      await tester.pumpAndSettle();
      expect(controller.homeShowFilter, HomeShowFilter.lossless);
      expect(find.text('Track 1'), findsNothing);

      // Open For You from Home header
      await tester.tap(find.byKey(const Key('home_for_you_btn')));
      await tester.pumpAndSettle();
      expect(find.byType(ForYouView), findsOneWidget);
      expect(find.byKey(const Key('for_you_reason_line')), findsOneWidget);
    },
  );

  testWidgets(
    'E4: Dont recommend appears in TrackActionSheet, excludes track, and Undo restores it',
    (tester) async {
      tester.view.physicalSize = const Size(1280, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final tracks = _library(22);
      final trainer = LocalAiTrainer();
      final controller = PlayerController(
        libraryTracks: tracks,
        aiTrainer: trainer,
      );
      addTearDown(controller.dispose);
      await tester.pumpWidget(MusicPlayerApp(controller: controller));
      await tester.pumpAndSettle();

      // Open TrackActionSheet via long press on Track 0 in Quick Picks
      await tester.longPress(find.text('Track 0').first);
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('track_action_dont_recommend')), findsOneWidget);
      await tester.tap(find.byKey(const Key('track_action_dont_recommend')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(controller.dislikedTrackIds, contains('t0'));
      expect(trainer.trainedEventCount, 1);
      expect(find.byKey(const Key('dont_recommend_undo_btn')), findsOneWidget);

      await tester.tap(find.byKey(const Key('dont_recommend_undo_btn')));
      await tester.pumpAndSettle();
      expect(controller.dislikedTrackIds, isNot(contains('t0')));
    },
  );
}
