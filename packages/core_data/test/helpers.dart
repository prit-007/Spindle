import 'dart:ffi';
import 'dart:io';

import 'package:core_data/core_data.dart';
import 'package:core_domain/core_domain.dart';
import 'package:drift/native.dart';
import 'package:sqlite3/open.dart';

AppDatabase openMemoryDb() {
  if (Platform.isLinux) {
    open.overrideFor(
      OperatingSystem.linux,
      () => DynamicLibrary.open('libsqlite3.so.0'),
    );
  }
  return AppDatabase(
    NativeDatabase.memory(
      setup: (db) {
        db.execute('PRAGMA foreign_keys = ON');
      },
    ),
  );
}

Track sampleTrack(
  String id, {
  String title = 'Track',
  String artist = 'Artist',
  String? album,
  Duration duration = const Duration(minutes: 3),
  String sourceId = 'local',
  Uri? uri,
}) => Track(
  id: id,
  title: title,
  artist: artist,
  album: album,
  duration: duration,
  sourceId: sourceId,
  uri: uri,
);
