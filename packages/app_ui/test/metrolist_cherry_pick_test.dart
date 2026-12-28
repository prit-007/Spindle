import 'package:app_ui/app_ui.dart';
import 'package:app_ui/src/screens/home_view.dart';
import 'package:core_domain/core_domain.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forui/forui.dart';
import 'package:material_ui/material_ui.dart' show MaterialApp;

class _FakeHistoryRepo implements PlayHistoryRepository {
  _FakeHistoryRepo(this.entries);
  final List<PlayHistoryEntry> entries;

  @override
  Future<void> recordPlay(PlayHistoryEntry entry) async => entries.add(entry);
  @override
  Future<List<PlayHistoryEntry>> recentPlays({int limit = 100}) async =>
      entries.take(limit).toList();
  @override
  Future<Map<String, int>> playCounts() async => {
    for (final e in entries)
      e.trackId: entries.where((x) => x.trackId == e.trackId).length,
  };
  @override
  Future<Map<String, DateTime>> firstPlayedAt() async => const {};
}

void main() {
  testWidgets(
    'HomeView navigates to HistoryView via History button and shows played tracks',
    (tester) async {
      final track = Track(
        id: 'h1',
        title: 'History Song',
        artist: 'Test Artist',
        duration: const Duration(minutes: 3),
        uri: Uri.parse('file:///h1.flac'),
      );
      final controller = PlayerController(
        libraryTracks: [track],
        playHistoryRepository: _FakeHistoryRepo([
          PlayHistoryEntry(trackId: 'h1', playedAt: DateTime.now()),
        ]),
      );
      addTearDown(controller.dispose);

      await tester.pumpWidget(
        FTheme(
          data: buildStudioDarkTheme(touch: true),
          child: MaterialApp(
            home: HomeView(controller: controller, onOpenAlbum: (_, _, [_]) {}),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('home_history_btn')));
      await tester.pumpAndSettle();

      expect(find.byType(HistoryView), findsOneWidget);
      expect(find.text('History Song'), findsOneWidget);
    },
  );

  testWidgets('AdaptiveShell opens KeyboardShortcutsOverlay on F1 hotkey', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final controller = PlayerController();
    addTearDown(controller.dispose);

    await tester.pumpWidget(MusicPlayerApp(controller: controller));
    await tester.pumpAndSettle();

    await tester.sendKeyDownEvent(LogicalKeyboardKey.f1);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.f1);
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('keyboard_shortcuts_sheet')), findsOneWidget);
  });

  test('PlayerController EQ profile CRUD creates unique IDs and loads/renames/deletes cleanly', () async {
    final controller = PlayerController();
    addTearDown(controller.dispose);

    await controller.saveEqProfile('Warm');
    await controller.saveEqProfile('Bass');
    expect(controller.eqProfiles, hasLength(2));
    expect(
      controller.eqProfiles[0].id,
      isNot(equals(controller.eqProfiles[1].id)),
    );

    final id = controller.eqProfiles.first.id;
    await controller.renameEqProfile(id, 'Warm Tube');
    expect(
      controller.eqProfiles.firstWhere((e) => e.id == id).name,
      'Warm Tube',
    );

    await controller.loadEqProfile(id);
    await controller.deleteEqProfile(id);
    expect(controller.eqProfiles, hasLength(1));
  });
}
