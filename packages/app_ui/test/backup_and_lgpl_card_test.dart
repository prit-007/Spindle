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
  testWidgets(
    'BackupRestoreView triggers system share/SAF export with .mplaybackup path',
    (tester) async {
      String? sharedPath;
      final controller = PlayerController(
        onBackupExport: () async => BackupResult(
          success: true,
          filePath: '/tmp/backup_123.mplaybackup',
          metadata: BackupMetadata(
            version: 1,
            createdAt: DateTime.utc(2026, 12, 16),
            schemaVersion: 14,
            trackCount: 12,
            playlistCount: 2,
            playCount: 40,
            includesArtwork: false,
            includesLyrics: true,
            includesWaveforms: true,
            deviceCount: 1,
          ),
        ),
        onShareBackupFile: (path) async {
          sharedPath = path;
        },
      );
      addTearDown(controller.dispose);

      await tester.pumpWidget(_wrap(BackupRestoreView(controller: controller)));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('backup_export_btn')));
      await tester.pumpAndSettle();

      expect(sharedPath, '/tmp/backup_123.mplaybackup');
      expect(find.byKey(const Key('backup_share_btn')), findsOneWidget);

      sharedPath = null;
      await tester.scrollUntilVisible(
        find.byKey(const Key('backup_share_btn')),
        150,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('backup_share_btn')));
      await tester.pumpAndSettle();
      expect(sharedPath, '/tmp/backup_123.mplaybackup');
    },
  );

  testWidgets(
    'SettingsView renders Audio Backend & LGPL-2.1+/3.0+ Attribution Card with driver and sample rate',
    (tester) async {
      final controller = PlayerController(
        tracks: const [
          Track(
            id: 't1',
            title: 'Hi-Res Track',
            artist: 'Artist',
            duration: Duration(minutes: 3),
            format: 'FLAC',
            sampleRate: 96000,
          ),
        ],
        audioBackendName: 'libmpv 0.38.0',
        audioDriverName: 'AAudio',
      );
      addTearDown(controller.dispose);

      await tester.pumpWidget(_wrap(SettingsView(controller: controller)));
      await tester.pumpAndSettle();

      expect(
        find.byKey(const Key('settings_audio_backend_card')),
        findsOneWidget,
      );
      expect(find.textContaining('libmpv 0.38.0'), findsOneWidget);
      expect(find.textContaining('AAudio'), findsOneWidget);
      expect(find.textContaining('96 kHz'), findsOneWidget);
      expect(find.textContaining('LGPL-2.1+'), findsOneWidget);
    },
  );
}
