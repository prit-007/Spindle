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
