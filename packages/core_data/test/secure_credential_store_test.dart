import 'dart:io';

import 'package:core_data/core_data.dart';
import 'package:test/test.dart';

void main() {
  test(
    'SecureCredentialStore persists and loads OpenSubsonic credentials',
    () async {
      final dir = await Directory.systemTemp.createTemp('cred_store_test_');
      addTearDown(() => dir.delete(recursive: true));

      final store = FileCredentialStore(File('${dir.path}/credentials.json'));
      expect(await store.loadOpenSubsonic(), isNull);

      await store.saveOpenSubsonic(
        const OpenSubsonicCredentials(
          baseUrl: 'https://navidrome.local',
          username: 'prit',
          token: 'tok123',
          salt: 'salt456',
        ),
      );

      final loaded = await store.loadOpenSubsonic();
      expect(loaded, isNotNull);
      expect(loaded!.baseUrl, 'https://navidrome.local');
      expect(loaded.username, 'prit');
      expect(loaded.token, 'tok123');
      expect(loaded.salt, 'salt456');

      await store.clearOpenSubsonic();
      expect(await store.loadOpenSubsonic(), isNull);
    },
  );
}
