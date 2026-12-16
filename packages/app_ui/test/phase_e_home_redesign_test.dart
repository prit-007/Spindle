import 'package:app_ui/app_ui.dart';
import 'package:app_ui/src/screens/home_view.dart';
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
    'HomeView shows calm small-library state and calm sections for a real library',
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
      expect(find.text('Morning Session'), findsNothing);

      final fullController = PlayerController(libraryTracks: _library(22));
      addTearDown(fullController.dispose);
      await tester.pumpWidget(
        MusicPlayerApp(key: const ValueKey('full'), controller: fullController),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('home_small_library_card')), findsNothing);
      expect(find.text('JUMP BACK IN'), findsNothing);
      expect(find.text('QUICK PICKS'), findsNothing);
      expect(find.text('ON ROTATION'), findsNothing);
      expect(find.text('SONIC MIXES'), findsNothing);
      expect(find.text('Recently Played'), findsOneWidget);
      expect(find.text('Recently Added'), findsOneWidget);
      expect(find.byKey(const Key('home_radio_btn')), findsOneWidget);
      expect(find.byKey(const Key('home_rewind_btn')), findsOneWidget);
      expect(find.byKey(const Key('home_shuffle_all_btn')), findsOneWidget);

      await tester.scrollUntilVisible(
        find.text('Mixes'),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      expect(find.text('Mixes'), findsOneWidget);
      expect(find.byKey(const Key('home_mood_row')), findsOneWidget);
    },
  );

  testWidgets(
    'Home mood filter and For You entry remain available without clutter labels',
    (tester) async {
      tester.view.physicalSize = const Size(1280, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final controller = PlayerController(libraryTracks: _library(24));
      addTearDown(controller.dispose);
      await tester.pumpWidget(MusicPlayerApp(controller: controller));
      await tester.pumpAndSettle();

      expect(find.text('Morning Session'), findsNothing);

      await tester.scrollUntilVisible(
        find.byKey(const Key('home_mood_row')),
        300,
        scrollable: find
            .descendant(
              of: find.byType(HomeView),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('home_mood_row')), findsOneWidget);

      await tester.tap(find.byKey(const Key('mood_pill_focus')));
      await tester.pumpAndSettle();
      expect(controller.homeMoodFilter, MoodFilter.focus);

      await tester.scrollUntilVisible(
        find.byKey(const Key('home_for_you_btn')),
        -300,
        scrollable: find
            .descendant(
              of: find.byType(HomeView),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      await tester.ensureVisible(find.byKey(const Key('home_for_you_btn')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('home_for_you_btn')));
      await tester.pumpAndSettle();
      expect(find.byType(ForYouView), findsOneWidget);
      expect(find.byKey(const Key('for_you_reason_line')), findsOneWidget);
    },
  );

  testWidgets(
    'Dont recommend still works from track actions and can be undone',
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

      await tester.scrollUntilVisible(
        find.text('Track 0').first,
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.longPress(find.text('Track 0').first);
      await tester.pumpAndSettle();

      expect(
        find.byKey(const Key('track_action_dont_recommend')),
        findsOneWidget,
      );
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
