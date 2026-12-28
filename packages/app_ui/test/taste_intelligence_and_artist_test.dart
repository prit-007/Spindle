import 'package:app_ui/app_ui.dart';
import 'package:core_domain/core_domain.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forui/forui.dart';

class _FakeHistoryRepo implements PlayHistoryRepository {
  _FakeHistoryRepo(this.entries);
  final List<PlayHistoryEntry> entries;

  @override
  Future<void> recordPlay(PlayHistoryEntry entry) async {}
  @override
  Future<List<PlayHistoryEntry>> recentPlays({int limit = 100}) async =>
      entries.take(limit).toList();
  @override
  Future<Map<String, int>> playCounts() async => {
    for (final e in entries)
      e.trackId: (entries.where((x) => x.trackId == e.trackId).length),
  };
  @override
  Future<Map<String, DateTime>> firstPlayedAt() async => const {};
}

void main() {
  testWidgets(
    'ArtistView renders organic portrait, listening duration, and Like/Dislike artist controls',
    (tester) async {
      final t1 = Track(
        id: 't1',
        title: 'Kun Faya Kun',
        artist: 'A.R. Rahman',
        album: 'Rockstar',
        duration: const Duration(minutes: 7),
      );
      final t2 = Track(
        id: 't2',
        title: 'Jai Ho',
        artist: 'AR RAHMAN',
        album: 'Slumdog Millionaire',
        duration: const Duration(minutes: 5),
      );
      final controller = PlayerController(
        libraryTracks: [t1, t2],
        onFetchArtistImage: (name) async =>
            Uri.parse('https://example.com/ar.jpg'),
      );
      addTearDown(controller.dispose);

      await tester.pumpWidget(
        FTheme(
          data: buildStudioDarkTheme(touch: true),
          child: Directionality(
            textDirection: TextDirection.ltr,
            child: ArtistView(
              artistName: 'A.R. Rahman',
              tracks: [t1, t2],
              controller: controller,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('artist_like_btn')), findsOneWidget);
      expect(find.byKey(const Key('artist_dislike_btn')), findsOneWidget);
      expect(find.textContaining('2 tracks'), findsOneWidget);

      await tester.tap(find.byKey(const Key('artist_like_btn')));
      await tester.pumpAndSettle();
      expect(controller.isArtistLiked('AR RAHMAN'), isTrue);
    },
  );

  testWidgets(
    'ListeningRewindView shows time-of-day bars, top albums, and interactive taste calibration',
    (tester) async {
      final now = DateTime.now();
      final t1 = Track(
        id: 't1',
        title: 'Kun Faya Kun',
        artist: 'A.R. Rahman',
        album: 'Rockstar',
        duration: const Duration(minutes: 7),
      );
      final history = _FakeHistoryRepo([
        PlayHistoryEntry(
          trackId: 't1',
          playedAt: DateTime(now.year, now.month, now.day, 9, 0),
          durationPlayed: const Duration(minutes: 6),
        ),
        PlayHistoryEntry(
          trackId: 't1',
          playedAt: DateTime(now.year, now.month, now.day, 23, 0),
          durationPlayed: const Duration(minutes: 4),
        ),
      ]);
      final controller = PlayerController(
        libraryTracks: [t1],
        playHistoryRepository: history,
      );
      addTearDown(controller.dispose);

      await tester.pumpWidget(
        FTheme(
          data: buildStudioDarkTheme(touch: true),
          child: Directionality(
            textDirection: TextDirection.ltr,
            child: ListeningRewindView(controller: controller),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('taste_calibration_card')), findsOneWidget);

      await tester.scrollUntilVisible(find.text('Time-of-Day Rhythm'), 200);
      expect(find.text('Time-of-Day Rhythm'), findsOneWidget);
      await tester.scrollUntilVisible(find.text('Top Albums'), 200);
      expect(find.text('Top Albums'), findsOneWidget);
      expect(find.text('Rockstar'), findsOneWidget);

      await tester.scrollUntilVisible(
        find.byKey(const Key('taste_calibration_option_0')),
        -200,
      );
      final beforeCount = controller.aiTrainedEventCount;
      await tester.tap(find.byKey(const Key('taste_calibration_option_0')));
      await tester.pumpAndSettle();

      expect(controller.aiTrainedEventCount, greaterThan(beforeCount));
      expect(find.byKey(const Key('taste_calibration_card')), findsNothing);
    },
  );

  testWidgets(
    'ListeningRewindView navigates to ListeningChartsView with Daily/Weekly/Monthly charts',
    (tester) async {
      final now = DateTime.now();
      final t1 = Track(
        id: 't1',
        title: 'Kun Faya Kun',
        artist: 'A.R. Rahman',
        album: 'Rockstar',
        duration: const Duration(minutes: 7),
      );
      final history = _FakeHistoryRepo([
        PlayHistoryEntry(
          trackId: 't1',
          playedAt: now.subtract(const Duration(days: 1)),
          durationPlayed: const Duration(minutes: 6),
        ),
        PlayHistoryEntry(
          trackId: 't1',
          playedAt: now.subtract(const Duration(days: 10)),
          durationPlayed: const Duration(minutes: 4),
        ),
      ]);
      final controller = PlayerController(
        libraryTracks: [t1],
        playHistoryRepository: history,
      );
      addTearDown(controller.dispose);

      await tester.pumpWidget(
        FTheme(
          data: buildStudioDarkTheme(touch: true),
          child: Directionality(
            textDirection: TextDirection.ltr,
            child: Navigator(
              onGenerateRoute: (_) => PageRouteBuilder<void>(
                pageBuilder: (_, _, _) =>
                    ListeningRewindView(controller: controller),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.scrollUntilVisible(
        find.byKey(const Key('open_listening_charts_tile')),
        200,
      );
      await tester.tap(find.byKey(const Key('open_listening_charts_tile')));
      await tester.pumpAndSettle();

      expect(find.text('Listening Charts'), findsOneWidget);
      expect(find.byKey(const Key('chart_period_daily')), findsOneWidget);
      expect(find.byKey(const Key('chart_period_weekly')), findsOneWidget);
      expect(find.byKey(const Key('chart_period_monthly')), findsOneWidget);

      await tester.tap(find.byKey(const Key('chart_period_weekly')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('chart_period_monthly')));
      await tester.pumpAndSettle();
    },
  );

  testWidgets(
    'ListeningRewindView launches ListeningRecapView story deck across all 5 recap slides',
    (tester) async {
      final now = DateTime.now();
      final t1 = Track(
        id: 't1',
        title: 'Kun Faya Kun',
        artist: 'A.R. Rahman',
        album: 'Rockstar',
        duration: const Duration(minutes: 7),
      );
      final history = _FakeHistoryRepo([
        PlayHistoryEntry(
          trackId: 't1',
          playedAt: DateTime(now.year, now.month, now.day, 23, 0),
          durationPlayed: const Duration(minutes: 6),
        ),
      ]);
      final controller = PlayerController(
        libraryTracks: [t1],
        playHistoryRepository: history,
        onFetchArtistImage: (_) async =>
            Uri.parse('https://example.com/ar.jpg'),
      );
      addTearDown(controller.dispose);

      await tester.pumpWidget(
        FTheme(
          data: buildStudioDarkTheme(touch: true),
          child: Directionality(
            textDirection: TextDirection.ltr,
            child: Navigator(
              onGenerateRoute: (_) => PageRouteBuilder<void>(
                pageBuilder: (_, _, _) =>
                    ListeningRewindView(controller: controller),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('open_recap_story_btn')));
      await tester.pumpAndSettle();

      expect(find.text('Your Listening Era'), findsOneWidget);

      await tester.tap(find.byKey(const Key('recap_next_btn')));
      await tester.pumpAndSettle();
      expect(find.text('Your Sound Rhythm'), findsOneWidget);

      await tester.tap(find.byKey(const Key('recap_next_btn')));
      await tester.pumpAndSettle();
      expect(find.text('#1 Artist Spotlight'), findsOneWidget);

      await tester.tap(find.byKey(const Key('recap_next_btn')));
      await tester.pumpAndSettle();
      expect(find.text('Top Tracks & Album'), findsOneWidget);

      await tester.tap(find.byKey(const Key('recap_next_btn')));
      await tester.pumpAndSettle();
      expect(find.text('Your Taste Fingerprint'), findsOneWidget);
    },
  );
}
