import 'package:app_ui/src/player_controller.dart';
import 'package:app_ui/src/screens/settings_view.dart';
import 'package:app_ui/src/theme/studio_dark_theme.dart';
import 'package:core_domain/core_domain.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forui/forui.dart';
import 'package:material_ui/material_ui.dart' show MaterialApp;

List<Track> _sampleLibrary() => [
      Track(
        id: 'seed',
        title: 'Midnight City',
        artist: 'M83',
        genre: 'Electronic',
        year: 2011,
        duration: const Duration(minutes: 4),
        uri: Uri.parse('file:///music/seed.flac'),
      ),
      Track(
        id: 'match-1',
        title: 'Wait',
        artist: 'M83',
        genre: 'Electronic',
        year: 2011,
        duration: const Duration(minutes: 5),
        uri: Uri.parse('file:///music/match1.flac'),
      ),
      Track(
        id: 'match-2',
        title: 'Nightcall',
        artist: 'Kavinsky',
        genre: 'Electronic',
        year: 2010,
        duration: const Duration(minutes: 4),
        uri: Uri.parse('file:///music/match2.flac'),
      ),
      Track(
        id: 'other',
        title: 'Acoustic Morning',
        artist: 'Folk Trio',
        genre: 'Acoustic',
        year: 2020,
        duration: const Duration(minutes: 3),
        uri: Uri.parse('file:///music/other.flac'),
      ),
    ];

void main() {
  test('PlayerController auto-queues AI recommendations when nearing queue end', () async {
    final library = _sampleLibrary();
    final controller = PlayerController(
      tracks: [library.first],
      libraryTracks: library,
    );
    addTearDown(controller.dispose);

    expect(controller.autoQueueEnabled, isTrue);
    expect(controller.queue.tracks, hasLength(1));

    // Triggering radio or advancing near end should auto-fill upcoming tracks.
    await controller.maybeAutoFillQueue();
    expect(controller.queue.tracks.length, greaterThan(1));
    expect(controller.queue.tracks.first.id, 'seed');
  });

  test('PlayerController does not auto-queue when autoQueueEnabled is false', () async {
    final library = _sampleLibrary();
    final controller = PlayerController(
      tracks: [library.first],
      libraryTracks: library,
    );
    addTearDown(controller.dispose);

    controller.setAutoQueueEnabled(false);
    expect(controller.autoQueueEnabled, isFalse);

    await controller.maybeAutoFillQueue();
    expect(controller.queue.tracks, hasLength(1));
  });

  test('startRadio uses AI recommender + curator and keeps current track in place', () async {
    final library = _sampleLibrary();
    final controller = PlayerController(
      tracks: [library.first],
      libraryTracks: library,
    );
    addTearDown(controller.dispose);

    await controller.startRadio(seed: library.first);

    expect(controller.currentTrack?.id, 'seed');
    expect(controller.queue.tracks.length, greaterThan(1));
    final ids = controller.queue.tracks.map((t) => t.id).toSet();
    expect(ids, containsAll(['seed', 'match-1', 'match-2']));
  });

  testWidgets('SettingsView exposes Auto-Queue AI Radio switch', (tester) async {
    final controller = PlayerController();
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      MaterialApp(
        home: FTheme(
          data: buildStudioDarkTheme(touch: true),
          child: SettingsView(controller: controller),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final finder = find.byKey(const Key('auto_queue_switch'));
    await tester.scrollUntilVisible(
      finder,
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await tester.pumpAndSettle();

    expect(controller.autoQueueEnabled, isFalse);
  });
}
