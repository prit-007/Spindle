import 'dart:io';

import 'package:core_domain/core_domain.dart';
import 'package:crypto/crypto.dart';

/// A confirmed group of byte-identical duplicate tracks.
final class DuplicateCandidateGroup {
  const DuplicateCandidateGroup({
    required this.sha256,
    required this.tracks,
  });

  final String sha256;
  final List<Track> tracks;
}

/// Two-stage duplicate detector:
/// 1) Group candidates by `(byteSize, durationBucket50ms, audioHash)`.
/// 2) Confirm exact duplicates via full-file SHA-256. Never deletes files.
final class DuplicateDetector {
  static Future<List<DuplicateCandidateGroup>> findDuplicates(
    List<Track> tracks, {
    Map<String, String> partialHashes = const {},
    Future<int?> Function(Uri uri)? sizeOf,
    Future<String?> Function(Uri uri)? sha256Of,
  }) async {
    final buckets = <String, List<Track>>{};
    for (final track in tracks) {
      final uri = track.uri;
      if (uri == null || uri.scheme != 'file') continue;
      final byteSize = sizeOf != null
          ? await sizeOf(uri)
          : await _defaultFileSize(uri);
      if (byteSize == null || byteSize <= 0) continue;
      final durationBucket = track.duration.inMilliseconds ~/ 50;
      final partial = partialHashes[track.id] ?? '';
      final key = '$byteSize:$durationBucket:$partial';
      buckets.putIfAbsent(key, () => <Track>[]).add(track);
    }

    final confirmed = <DuplicateCandidateGroup>[];
    for (final candidates in buckets.values) {
      if (candidates.length < 2) continue;
      final bySha = <String, List<Track>>{};
      for (final track in candidates) {
        final uri = track.uri!;
        final digest = sha256Of != null
            ? await sha256Of(uri)
            : await _defaultFileSha256(uri);
        if (digest == null) continue;
        bySha.putIfAbsent(digest, () => <Track>[]).add(track);
      }
      for (final entry in bySha.entries) {
        if (entry.value.length >= 2) {
          confirmed.add(
            DuplicateCandidateGroup(sha256: entry.key, tracks: entry.value),
          );
        }
      }
    }
    return confirmed;
  }

  static Future<int?> _defaultFileSize(Uri uri) async {
    final file = File.fromUri(uri);
    if (!await file.exists()) return null;
    return file.length();
  }

  static Future<String?> _defaultFileSha256(Uri uri) async {
    final file = File.fromUri(uri);
    if (!await file.exists()) return null;
    final digest = await sha256.bind(file.openRead()).first;
    return digest.toString();
  }
}
