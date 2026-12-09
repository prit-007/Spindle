import 'dart:convert';

import 'package:audio_engine/src/artwork/itunes_artwork_client.dart';
import 'package:core_domain/core_domain.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  test('ItunesArtworkClient upgrades 100x100bb artwork to 600x600bb', () async {
    Uri? requestedUri;
    final client = MockClient((request) async {
      requestedUri = request.url;
      return http.Response(
        jsonEncode({
          'resultCount': 1,
          'results': [
            {
              'artworkUrl100':
                  'https://is1-ssl.mzstatic.com/image/thumb/Music/v4/100x100bb.jpg',
            },
          ],
        }),
        200,
      );
    });

    final artworkClient = ItunesArtworkClient(httpClient: client);
    addTearDown(artworkClient.dispose);

    final uri = await artworkClient.fetch(
      const Track(
        id: '1',
        title: '002 Jaan Se Guzarte Hain (feat. Khan Saab)',
        artist: 'Shashwat Sachdev',
      ),
    );

    expect(requestedUri?.host, 'itunes.apple.com');
    expect(
      uri.toString(),
      'https://is1-ssl.mzstatic.com/image/thumb/Music/v4/600x600bb.jpg',
    );
  });

  test('ItunesArtworkClient returns null on miss or network failure', () async {
    final client = MockClient((_) async => throw Exception('offline'));
    final artworkClient = ItunesArtworkClient(httpClient: client);
    addTearDown(artworkClient.dispose);

    final uri = await artworkClient.fetch(
      const Track(id: '1', title: 'Test', artist: 'Artist'),
    );
    expect(uri, isNull);
  });
}
