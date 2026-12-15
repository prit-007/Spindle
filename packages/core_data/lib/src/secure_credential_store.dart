import 'dart:convert';
import 'dart:io';

/// Persisted OpenSubsonic / Navidrome connection credentials.
final class OpenSubsonicCredentials {
  const OpenSubsonicCredentials({
    required this.baseUrl,
    required this.username,
    required this.token,
    required this.salt,
  });

  factory OpenSubsonicCredentials.fromJson(Map<String, dynamic> json) =>
      OpenSubsonicCredentials(
        baseUrl: json['baseUrl'] as String,
        username: json['username'] as String,
        token: json['token'] as String,
        salt: json['salt'] as String,
      );

  final String baseUrl;
  final String username;
  final String token;
  final String salt;

  Map<String, dynamic> toJson() => <String, dynamic>{
        'baseUrl': baseUrl,
        'username': username,
        'token': token,
        'salt': salt,
      };
}

/// Persistence boundary for plugin credentials.
abstract interface class CredentialStore {
  Future<void> saveOpenSubsonic(OpenSubsonicCredentials credentials);

  Future<OpenSubsonicCredentials?> loadOpenSubsonic();

  Future<void> clearOpenSubsonic();
}

/// Owner-only (`0600`) file-backed [CredentialStore] inside app support storage.
final class FileCredentialStore implements CredentialStore {
  FileCredentialStore(this._file);

  final File _file;

  @override
  Future<void> saveOpenSubsonic(OpenSubsonicCredentials credentials) async {
    if (!await _file.parent.exists()) {
      await _file.parent.create(recursive: true);
    }
    await _file.writeAsString(jsonEncode(credentials.toJson()), flush: true);
    if (!Platform.isWindows) {
      await Process.run('chmod', ['600', _file.path]);
    }
  }

  @override
  Future<OpenSubsonicCredentials?> loadOpenSubsonic() async {
    if (!await _file.exists()) return null;
    try {
      final raw = jsonDecode(await _file.readAsString());
      if (raw is Map<String, dynamic>) {
        return OpenSubsonicCredentials.fromJson(raw);
      }
    } on Object {
      return null;
    }
    return null;
  }

  @override
  Future<void> clearOpenSubsonic() async {
    if (await _file.exists()) {
      await _file.delete();
    }
  }
}

/// Platform-agnostic key-value boundary for Keystore / Keychain storage.
abstract interface class SecureKeyValueStorage {
  Future<void> write({required String key, required String value});
  Future<String?> read({required String key});
  Future<void> delete({required String key});
}

/// Keystore-backed [CredentialStore] with one-time migration from a legacy
/// [FileCredentialStore].
final class SecureCredentialStore implements CredentialStore {
  SecureCredentialStore(this._storage);

  static const String _openSubsonicKey = 'opensubsonic_credentials_v1';
  final SecureKeyValueStorage _storage;

  @override
  Future<void> saveOpenSubsonic(OpenSubsonicCredentials credentials) =>
      _storage.write(
        key: _openSubsonicKey,
        value: jsonEncode(credentials.toJson()),
      );

  @override
  Future<OpenSubsonicCredentials?> loadOpenSubsonic() async {
    final raw = await _storage.read(key: _openSubsonicKey);
    if (raw == null || raw.isEmpty) return null;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        return OpenSubsonicCredentials.fromJson(decoded);
      }
    } on Object {
      return null;
    }
    return null;
  }

  @override
  Future<void> clearOpenSubsonic() => _storage.delete(key: _openSubsonicKey);

  /// Migrates legacy file-stored credentials to secure storage and deletes
  /// the legacy file.
  Future<bool> migrateFromFile(FileCredentialStore legacy) async {
    final existing = await legacy.loadOpenSubsonic();
    if (existing == null) return false;
    await saveOpenSubsonic(existing);
    await legacy.clearOpenSubsonic();
    return true;
  }
}
