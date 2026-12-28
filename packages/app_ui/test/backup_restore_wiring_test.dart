import 'package:app_ui/app_ui.dart';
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
  testWidgets('SettingsView Backup & Restore tile pushes BackupRestoreView', (
    tester,
  ) async {
    final controller = PlayerController(
      onBackupExport: () async => const BackupResult(success: true),
      onBackupImport: (_) async => const RestoreResult(success: true),
    );
    addTearDown(controller.dispose);

    // Wiring contract: BackupRestoreView's export/import actions are backed by
    // controller callbacks provided by the composition root (bootstrap).
    expect(controller.onBackupExport, isNotNull);
    expect(controller.onBackupImport, isNotNull);

    await tester.pumpWidget(_wrap(SettingsView(controller: controller)));
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
      find.byKey(const Key('settings_backup_restore_tile')),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('settings_backup_restore_tile')));
    await tester.pumpAndSettle();

    expect(find.byType(BackupRestoreView), findsOneWidget);
  });

  testWidgets('BackupRestoreView export invokes controller backup callback', (
    tester,
  ) async {
    var exportCalls = 0;
    final controller = PlayerController(
      onBackupExport: () async {
        exportCalls++;
        return const BackupResult(success: true);
      },
      onBackupImport: (_) async => const RestoreResult(success: true),
    );
    addTearDown(controller.dispose);

    await tester.pumpWidget(_wrap(BackupRestoreView(controller: controller)));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('backup_export_btn')));
    await tester.pumpAndSettle();

    expect(exportCalls, 1);
    expect(find.text('Backup exported successfully'), findsOneWidget);
  });

  testWidgets(
    'BackupRestoreView Choose File button populates import path from onPickBackupFile',
    (tester) async {
      String? importedPath;
      final controller = PlayerController(
        onPickBackupFile: () async => '/sdcard/Download/transfer.mplaybackup',
        onBackupImport: (path) async {
          importedPath = path;
          return const RestoreResult(success: true);
        },
      );
      addTearDown(controller.dispose);

      await tester.pumpWidget(_wrap(BackupRestoreView(controller: controller)));
      await tester.pumpAndSettle();

      await tester.scrollUntilVisible(
        find.byKey(const Key('backup_pick_file_btn')),
        150,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('backup_pick_file_btn')));
      await tester.pumpAndSettle();

      expect(
        find.text('/sdcard/Download/transfer.mplaybackup'),
        findsOneWidget,
      );

      await tester.tap(find.byKey(const Key('backup_import_btn')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('confirm_dialog_proceed_btn')));
      await tester.pumpAndSettle();

      expect(importedPath, '/sdcard/Download/transfer.mplaybackup');
    },
  );

  test('PlayerController exportPortableSettingsSnapshot and applyPortableSettingsSnapshot round-trip settings and presets', () async {
    final source = PlayerController();
    addTearDown(source.dispose);
    source.setThemePreset(PlayerThemePreset.metrolist);
    source.setBlurAmbientBackdrop(false);
    source.setAutoQueueEnabled(false);
    source.toggleSmartReplace(false);
    await source.applyEqPreset(EqPreset.bassBoost);
    await source.setCrossfade(const Duration(seconds: 4));
    source.addCustomRadioScanUrl(
      Uri.parse('https://radio.example.com/list.m3u'),
    );

    final snapshot = source.exportPortableSettingsSnapshot();

    final target = PlayerController();
    addTearDown(target.dispose);
    await target.applyPortableSettingsSnapshot(snapshot);

    expect(target.themePreset, PlayerThemePreset.metrolist);
    expect(target.blurAmbientBackdrop, isFalse);
    expect(target.autoQueueEnabled, isFalse);
    expect(target.smartReplaceEnabled, isFalse);
    expect(target.selectedPreset, EqPreset.bassBoost);
    expect(target.dspProfile.crossfade, const Duration(seconds: 4));
    expect(
      target.customRadioScanUrls,
      contains(Uri.parse('https://radio.example.com/list.m3u')),
    );
  });
}
