import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  const packageId = 'com.devparadise.spindle';
  const appName = 'Spindle';

  String read(String relativePath) =>
      File('${Directory.current.path}/$relativePath').readAsStringSync();

  bool exists(String relativePath) =>
      File('${Directory.current.path}/$relativePath').existsSync();

  group('app identity', () {
    test(
      'Android namespace and applicationId use the canonical package id',
      () {
        final gradle = read('android/app/build.gradle.kts');
        expect(gradle, contains('namespace = "$packageId"'));
        expect(gradle, contains('applicationId = "$packageId"'));
        expect(gradle, isNot(contains('dev.musicplayer')));
      },
    );

    test('Android launcher label is the canonical app name', () {
      final manifest = read('android/app/src/main/AndroidManifest.xml');
      expect(manifest, contains('android:label="$appName"'));
    });

    test('MainActivity uses the canonical Kotlin package and channel', () {
      const ktPath =
          'android/app/src/main/kotlin/com/devparadise/spindle/MainActivity.kt';
      expect(
        exists(ktPath),
        isTrue,
        reason: 'MainActivity must live in the new package directory',
      );
      final kt = read(ktPath);
      expect(kt, contains('package com.devparadise.spindle'));
      expect(
        kt,
        contains('private val channelName = "$packageId/media_scanner"'),
      );
    });

    test('Dart media scanner channel matches the native channel', () {
      final bootstrap = read('lib/bootstrap.dart');
      expect(
        bootstrap,
        contains("MethodChannel(\n  '$packageId/media_scanner',\n)"),
      );
    });

    test('iOS bundle identifier and display name are canonical', () {
      final pbxproj = read('ios/Runner.xcodeproj/project.pbxproj');
      expect(pbxproj, isNot(contains('dev.musicplayer')));
      expect(pbxproj, contains('PRODUCT_BUNDLE_IDENTIFIER = $packageId;'));

      final plist = read('ios/Runner/Info.plist');
      expect(plist, contains('<string>$appName</string>'));
      expect(plist, isNot(contains('<string>player_app</string>')));
    });

    test('macOS bundle identifier and product name are canonical', () {
      final xcconfig = read('macos/Runner/Configs/AppInfo.xcconfig');
      expect(xcconfig, contains('PRODUCT_NAME = $appName'));
      expect(xcconfig, contains('PRODUCT_BUNDLE_IDENTIFIER = $packageId'));

      final pbxproj = read('macos/Runner.xcodeproj/project.pbxproj');
      expect(pbxproj, isNot(contains('dev.musicplayer')));

      final scheme = read(
        'macos/Runner.xcodeproj/xcshareddata/xcschemes/Runner.xcscheme',
      );
      expect(scheme, isNot(contains('player_app.app')));
      expect(scheme, contains('BuildableName = "$appName.app"'));
    });

    test('Linux GTK application id is canonical', () {
      final cmake = read('linux/CMakeLists.txt');
      expect(cmake, contains('set(APPLICATION_ID "$packageId")'));
    });

    test('Windows product metadata is canonical', () {
      final rc = read('windows/runner/Runner.rc');
      expect(rc, contains('VALUE "ProductName", "$appName"'));
      expect(rc, isNot(contains('dev.musicplayer')));
    });

    test('hardware verification docs use the canonical package id', () {
      final doc = read('../../docs/hardware_verification.md');
      expect(doc, contains('adb shell am start -n $packageId/.MainActivity'));
      expect(doc, isNot(contains('dev.musicplayer.player_app')));
    });
  });
}
