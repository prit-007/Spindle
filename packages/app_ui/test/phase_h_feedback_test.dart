import 'package:app_ui/app_ui.dart';
import 'package:app_ui/src/screens/home_view.dart';
import 'package:app_ui/src/undo/undo_controller.dart';
import 'package:core_domain/core_domain.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forui/forui.dart';

Widget _wrapWithApp(Widget child) {
  final theme = buildStudioDarkTheme(touch: false);
  return WidgetsApp(
    color: const Color(0xFF090A0D),
    onGenerateRoute: (_) => PageRouteBuilder<void>(
      pageBuilder: (context, _, _) => FTheme(data: theme, child: child),
    ),
  );
}

void main() {
  test(
    'H1: UndoController 4s expiry and replacement semantics with fake clock',
    () async {
      var now = DateTime(2026, 1, 1, 12, 0, 0);
      final undo = UndoController(clock: () => now);

      var restoredFirst = false;
      var restoredSecond = false;
      undo.register(label: 'First', undo: () => restoredFirst = true);
      expect(undo.hasPendingUndo, isTrue);

      // Second action replaces first
      undo.register(label: 'Second', undo: () => restoredSecond = true);
      expect(undo.current?.label, 'Second');

      // Still valid at 3.9s
      now = now.add(const Duration(milliseconds: 3900));
      expect(undo.hasPendingUndo, isTrue);

      // Expired at 4.0s
      now = now.add(const Duration(milliseconds: 100));
      expect(undo.hasPendingUndo, isFalse);
      expect(await undo.undo(), isFalse);
      expect(restoredFirst, isFalse);
      expect(restoredSecond, isFalse);

      // Valid undo restores state
      undo.register(label: 'Restorable', undo: () => restoredSecond = true);
      expect(await undo.undo(), isTrue);
      expect(restoredSecond, isTrue);
      expect(undo.hasPendingUndo, isFalse);
      undo.dispose();
    },
  );

  test('H1: PlayerController queue removal and dontRecommend register undo closures', () async {
    final controller = PlayerController();
    addTearDown(controller.dispose);

    final initialCount = controller.queue.length;
    final firstTrack = controller.queue.tracks.first;
    controller.removeFromQueue(0);
    expect(controller.queue.length, initialCount - 1);
    expect(controller.undoController.hasPendingUndo, isTrue);
    await controller.undoController.undo();
    expect(controller.queue.length, initialCount);

    controller.dontRecommendTrack(firstTrack);
    expect(controller.dislikedTrackIds, contains(firstTrack.id));
    await controller.undoController.undo();
    expect(controller.dislikedTrackIds, isNot(contains(firstTrack.id)));
  });

  testWidgets(
    'H2/H4: CacheManagementView confirms destructive clears and displays low-storage & cache-limit warnings',
    (tester) async {
      tester.view.physicalSize = const Size(1000, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      var artworkCleared = false;
      final controller = PlayerController(
        onAnalyzeStorage: () async => const CacheStats(
          libraryBytes: 100 * 1024 * 1024,
          streamCacheBytes: 400 * 1024 * 1024,
          artworkCacheBytes: 200 * 1024 * 1024,
          orphanBytes: 10 * 1024 * 1024,
          orphanCount: 3,
        ),
        onClearArtworkCache: () async => artworkCleared = true,
      );
      addTearDown(controller.dispose);
      controller.setFreeStorageBytes(500 * 1024 * 1024); // < 1 GB
      controller.setCacheLimitBytes(
        300 * 1024 * 1024,
      ); // cache is 610 MB > 300 MB

      await tester.pumpWidget(
        _wrapWithApp(CacheManagementView(controller: controller)),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('low_storage_warning')), findsOneWidget);
      expect(find.byKey(const Key('cache_limit_warning')), findsOneWidget);

      await tester.scrollUntilVisible(
        find.byKey(const Key('cache_clear_artwork_btn')),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(find.byKey(const Key('cache_clear_artwork_btn')));
      await tester.pumpAndSettle();

      // Confirmation dialog shown; not cleared yet
      expect(
        find.byKey(const Key('confirm_dialog_proceed_btn')),
        findsOneWidget,
      );
      expect(artworkCleared, isFalse);

      await tester.tap(find.byKey(const Key('confirm_dialog_proceed_btn')));
      await tester.pumpAndSettle();
      expect(artworkCleared, isTrue);
    },
  );

  testWidgets(
    'H2: BackupRestoreView confirms before overwriting library on import',
    (tester) async {
      var imported = false;
      final controller = PlayerController(
        onBackupImport: (path) async {
          imported = true;
          return const RestoreResult(success: true);
        },
      );
      addTearDown(controller.dispose);

      await tester.pumpWidget(
        _wrapWithApp(BackupRestoreView(controller: controller)),
      );
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(FTextField).first, '/tmp/backup.json');
      await tester.pumpAndSettle();

      await tester.scrollUntilVisible(
        find.byKey(const Key('backup_import_btn')),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(find.byKey(const Key('backup_import_btn')));
      await tester.pumpAndSettle();

      expect(
        find.byKey(const Key('confirm_dialog_proceed_btn')),
        findsOneWidget,
      );
      expect(imported, isFalse);

      await tester.tap(find.byKey(const Key('confirm_dialog_proceed_btn')));
      await tester.pumpAndSettle();
      expect(imported, isTrue);
    },
  );

  testWidgets(
    'H4: HomeView and LibraryView show Offline. Showing local music. when offline with online sources enabled',
    (tester) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final controller = PlayerController();
      addTearDown(controller.dispose);
      controller.setOffline(true);
      controller.setHasOnlineSourcesEnabled(true);

      await tester.pumpWidget(
        _wrapWithApp(
          HomeView(controller: controller, onOpenAlbum: (_, _, [_]) {}),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        find.byKey(const Key('offline_local_only_banner')),
        findsOneWidget,
      );
      expect(find.text('Offline. Showing local music.'), findsOneWidget);

      await tester.pumpWidget(
        _wrapWithApp(LibraryView(controller: controller)),
      );
      await tester.pumpAndSettle();
      expect(
        find.byKey(const Key('offline_local_only_banner')),
        findsOneWidget,
      );
    },
  );
}
