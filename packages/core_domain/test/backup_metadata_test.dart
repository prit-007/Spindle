import 'package:core_domain/core_domain.dart';
import 'package:test/test.dart';

void main() {
  group('BackupMetadata', () {
    test('creates and round-trips copyWith', () {
      final metadata = BackupMetadata(
        version: 1,
        createdAt: DateTime(2026, 6, 15, 12, 0, 0),
        schemaVersion: 9,
        trackCount: 150,
        playlistCount: 5,
        playCount: 300,
        includesArtwork: true,
        includesLyrics: false,
        includesWaveforms: true,
        deviceCount: 2,
      );

      expect(metadata.version, 1);
      expect(metadata.createdAt, DateTime(2026, 6, 15, 12, 0, 0));
      expect(metadata.schemaVersion, 9);
      expect(metadata.trackCount, 150);
      expect(metadata.playlistCount, 5);
      expect(metadata.playCount, 300);
      expect(metadata.includesArtwork, isTrue);
      expect(metadata.includesLyrics, isFalse);
      expect(metadata.includesWaveforms, isTrue);
      expect(metadata.deviceCount, 2);

      final updated = metadata.copyWith(trackCount: 200, includesLyrics: true);
      expect(updated.trackCount, 200);
      expect(updated.includesLyrics, isTrue);
      expect(updated.version, 1); // unchanged
    });

    test('equality and hashCode', () {
      final a = BackupMetadata(
        version: 1,
        createdAt: DateTime(2026, 1, 1),
        schemaVersion: 9,
        trackCount: 10,
        playlistCount: 1,
        playCount: 5,
        includesArtwork: true,
        includesLyrics: true,
        includesWaveforms: false,
        deviceCount: 1,
      );
      final b = BackupMetadata(
        version: 1,
        createdAt: DateTime(2026, 1, 1),
        schemaVersion: 9,
        trackCount: 10,
        playlistCount: 1,
        playCount: 5,
        includesArtwork: true,
        includesLyrics: true,
        includesWaveforms: false,
        deviceCount: 1,
      );
      final c = BackupMetadata(
        version: 1,
        createdAt: DateTime(2026, 1, 1),
        schemaVersion: 9,
        trackCount: 11,
        playlistCount: 1,
        playCount: 5,
        includesArtwork: true,
        includesLyrics: true,
        includesWaveforms: false,
        deviceCount: 1,
      );

      expect(a, b);
      expect(a.hashCode, b.hashCode);
      expect(a, isNot(c));
    });

    test('toString includes key stats', () {
      final metadata = BackupMetadata(
        version: 1,
        createdAt: DateTime(2026, 6, 15),
        schemaVersion: 9,
        trackCount: 42,
        playlistCount: 3,
        playCount: 100,
        includesArtwork: true,
        includesLyrics: false,
        includesWaveforms: true,
        deviceCount: 1,
      );
      expect(metadata.toString(), contains('v1'));
      expect(metadata.toString(), contains('9 schema'));
      expect(metadata.toString(), contains('42 tracks'));
      expect(metadata.toString(), contains('3 playlists'));
    });

    test('BackupResult and RestoreResult', () {
      final metadata = BackupMetadata(
        version: 1,
        createdAt: DateTime(2026, 6, 15),
        schemaVersion: 9,
        trackCount: 1,
        playlistCount: 0,
        playCount: 0,
        includesArtwork: false,
        includesLyrics: false,
        includesWaveforms: false,
        deviceCount: 0,
      );

      final successResult = BackupResult(success: true, metadata: metadata);
      expect(successResult.success, isTrue);
      expect(successResult.metadata, metadata);

      final failureResult = BackupResult(success: false, error: 'disk full');
      expect(failureResult.success, isFalse);
      expect(failureResult.error, 'disk full');

      final restoreSuccess = RestoreResult(success: true, metadata: metadata);
      expect(restoreSuccess.success, isTrue);
      expect(restoreSuccess.metadata, metadata);

      final restoreFailure = RestoreResult(
        success: false,
        error: 'corrupt archive',
      );
      expect(restoreFailure.success, isFalse);
      expect(restoreFailure.error, 'corrupt archive');
    });

    test('backupFormatVersion constant', () {
      expect(backupFormatVersion, 1);
    });
  });
}
