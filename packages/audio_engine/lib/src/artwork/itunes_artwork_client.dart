import 'dart:convert';

import 'package:core_domain/core_domain.dart';
import 'package:http/http.dart' as http;

/// Fetches high-resolution album/track poster URIs from the iTunes Search API.
///
/// Only invoked by the coordinator/controller when the user has explicitly
/// enabled online artwork consent.
final class ItunesArtworkClient {
  ItunesArtworkClient({http.Client? httpClient})
    : _httpClient = httpClient ?? http.Client();

  final http.Client _httpClient;

  static final _leadingTrackNumber = RegExp(r'^\d{1,3}[\s._-]+');
  static final _parenTag = RegExp(r'\s*[\(\[].*?[\)\]]');

  /// Queries iTunes Search for [track] and returns a 600x600 poster URI, or null.
  Future<Uri?> fetch(Track track) async {
    final cleanedTitle = track.title
        .replaceAll(_leadingTrackNumber, '')
        .replaceAll(_parenTag, '')
        .trim();
    final artist = track.artist == 'Unknown Artist' ? '' : track.artist.trim();
    final term = '$cleanedTitle $artist'.trim();
    if (term.isEmpty) {
      return null;
    }

    final uri = Uri.https('itunes.apple.com', '/search', {
      'term': term,
      'media': 'music',
      'entity': 'song',
      'limit': '1',
    });

    try {
      final response = await _httpClient
          .get(uri)
          .timeout(const Duration(seconds: 6));
      if (response.statusCode != 200) {
        return null;
      }
      final body = jsonDecode(response.body);
      if (body is! Map<String, dynamic>) {
        return null;
      }
      final results = body['results'];
      if (results is! List || results.isEmpty) {
        return null;
      }
      final first = results.first;
      if (first is! Map<String, dynamic>) {
        return null;
      }
      final rawUrl = first['artworkUrl100'] as String?;
      if (rawUrl == null || rawUrl.isEmpty) {
        return null;
      }
      return Uri.tryParse(rawUrl.replaceAll('100x100bb', '600x600bb'));
    } on Object {
      return null;
    }
  }

  /// Releases the underlying HTTP client.
  void dispose() => _httpClient.close();
}
