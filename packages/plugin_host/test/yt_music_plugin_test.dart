import 'dart:convert';

import 'package:core_domain/core_domain.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:plugin_host/plugin_host.dart';
import 'package:test/test.dart';

void main() {
  group('YtMusicPlugin', () {
    test(
      'searchTracks parses Piped music_songs JSON into remote Tracks',
      () async {
        final mockClient = MockClient((request) async {
          expect(request.url.path, '/search');
          expect(request.url.queryParameters['q'], 'lofi beats');
          expect(request.url.queryParameters['filter'], 'music_songs');
          return http.Response(
            jsonEncode({
              'items': [
                {
                  'url': '/watch?v=abc123XYZ',
                  'title': 'Midnight Study',
                  'uploaderName': 'Chillhop',
                  'duration': 185,
                  'thumbnail': 'https://pipedproxy.kavin.rocks/thumb.jpg',
                },
              ],
            }),
            200,
            headers: const {'content-type': 'application/json; charset=utf-8'},
          );
        });

        final plugin = YtMusicPlugin(
          httpClient: AllowlistedHttpClient(
            allowedDomains: const {'pipedapi.kavin.rocks'},
            inner: mockClient,
          ),
        );

        final tracks = await plugin.searchTracks('lofi beats', limit: 10);
        expect(tracks, hasLength(1));
        final track = tracks.first;
        expect(track.id, 'abc123XYZ');
        expect(track.title, 'Midnight Study');
        expect(track.artist, 'Chillhop');
        expect(track.duration, const Duration(seconds: 185));
        expect(track.sourceId, 'ytmusic');
      },
    );

    test(
      'resolveStream selects audio stream matching requested AudioQuality',
      () async {
        final mockClient = MockClient((request) async {
          expect(request.url.path, '/streams/abc123XYZ');
          return http.Response(
            jsonEncode({
              'audioStreams': [
                {
                  'url': 'https://cdn.example.com/low.m4a',
                  'codec': 'mp4a.40.2',
                  'bitrate': 64000,
                },
                {
                  'url': 'https://cdn.example.com/high.opus',
                  'codec': 'opus',
                  'bitrate': 160000,
                },
              ],
            }),
            200,
            headers: const {'content-type': 'application/json; charset=utf-8'},
          );
        });

        final plugin = YtMusicPlugin(
          httpClient: AllowlistedHttpClient(
            allowedDomains: const {'pipedapi.kavin.rocks'},
            inner: mockClient,
          ),
        );

        final high = await plugin.resolveStream(
          'abc123XYZ',
          preferred: AudioQuality.high,
        );
        expect(high.url.toString(), 'https://cdn.example.com/high.opus');
        expect(high.codec, 'opus');
        expect(high.bitrateKbps, 160);

        final low = await plugin.resolveStream(
          'abc123XYZ',
          preferred: AudioQuality.low,
        );
        expect(low.url.toString(), 'https://cdn.example.com/low.m4a');
        expect(low.bitrateKbps, 64);
      },
    );

    test(
      'resolveStream throws PluginNetworkException on HTTP error status',
      () async {
        final mockClient = MockClient(
          (_) async => http.Response('rate limited', 429),
        );
        final plugin = YtMusicPlugin(
          httpClient: AllowlistedHttpClient(
            allowedDomains: const {'pipedapi.kavin.rocks'},
            inner: mockClient,
          ),
        );

        await expectLater(
          plugin.resolveStream('abc123XYZ'),
          throwsA(
            isA<PluginNetworkException>().having(
              (e) => e.statusCode,
              'statusCode',
              429,
            ),
          ),
        );
      },
    );

    test(
      'searchTracks falls back across public Piped mirrors when primary fails',
      () async {
        final hostsTried = <String>[];
        final mockClient = MockClient((request) async {
          hostsTried.add(request.url.host);
          if (request.url.host == 'pipedapi.kavin.rocks') {
            return http.Response('rate limited', 429);
          }
          return http.Response(
            '{"items":[{"url":"/watch?v=xyz123","title":"Mirrored Song","uploaderName":"Artist","duration":180}]}',
            200,
          );
        });
        final plugin = YtMusicPlugin(
          fallbackInstanceUrls: const [
            'https://pipedapi.kavin.rocks',
            'https://pipedapi.adminforge.de',
          ],
          httpClient: AllowlistedHttpClient(
            allowedDomains: const {
              'pipedapi.kavin.rocks',
              'pipedapi.adminforge.de',
            },
            inner: mockClient,
          ),
        );

        final results = await plugin.searchTracks('mirrored');
        expect(hostsTried, ['pipedapi.kavin.rocks', 'pipedapi.adminforge.de']);
        expect(results, hasLength(1));
        expect(results.first.title, 'Mirrored Song');
      },
    );

    test('searchTracks uses YouTube Music InnerTube WEB_REMIX when allowlisted', () async {
      final mockClient = MockClient((request) async {
        expect(request.method, 'POST');
        expect(request.url.host, 'music.youtube.com');
        expect(request.url.path, '/youtubei/v1/search');
        final body = jsonDecode(request.body) as Map<String, dynamic>;
        expect(body['query'], 'nightcall');
        expect(
          (body['context'] as Map<String, dynamic>)['client']['clientName'],
          'WEB_REMIX',
        );
        return http.Response(
          jsonEncode({
            'contents': {
              'tabbedSearchResultsRenderer': {
                'tabs': [
                  {
                    'tabRenderer': {
                      'content': {
                        'sectionListRenderer': {
                          'contents': [
                            {
                              'musicShelfRenderer': {
                                'contents': [
                                  {
                                    'musicResponsiveListItemRenderer': {
                                      'playlistItemData': {
                                        'videoId': 'MV_3Dpw-BRY',
                                      },
                                      'thumbnail': {
                                        'musicThumbnailRenderer': {
                                          'thumbnail': {
                                            'thumbnails': [
                                              {
                                                'url': 'https://lh3.googleusercontent.com/small.jpg',
                                                'width': 60,
                                              },
                                              {
                                                'url': 'https://lh3.googleusercontent.com/large.jpg',
                                                'width': 544,
                                              },
                                            ],
                                          },
                                        },
                                      },
                                      'flexColumns': [
                                        {
                                          'musicResponsiveListItemFlexColumnRenderer':
                                              {
                                                'text': {
                                                  'runs': [
                                                    {'text': 'Nightcall'},
                                                  ],
                                                },
                                              },
                                        },
                                        {
                                          'musicResponsiveListItemFlexColumnRenderer':
                                              {
                                                'text': {
                                                  'runs': [
                                                    {'text': 'Kavinsky'},
                                                    {'text': ' • '},
                                                    {'text': 'OutRun'},
                                                    {'text': ' • '},
                                                    {'text': '4:18'},
                                                  ],
                                                },
                                              },
                                        },
                                      ],
                                    },
                                  },
                                ],
                              },
                            },
                          ],
                        },
                      },
                    },
                  },
                ],
              },
            },
          }),
          200,
          headers: const {'content-type': 'application/json; charset=utf-8'},
        );
      });

      final plugin = YtMusicPlugin(
        httpClient: AllowlistedHttpClient(
          allowedDomains: const {
            'music.youtube.com',
            'www.youtube.com',
            'pipedapi.kavin.rocks',
          },
          inner: mockClient,
        ),
      );

      final tracks = await plugin.searchTracks('nightcall');
      expect(tracks, hasLength(1));
      final track = tracks.first;
      expect(track.id, 'MV_3Dpw-BRY');
      expect(track.title, 'Nightcall');
      expect(track.artist, 'Kavinsky');
      expect(track.album, 'OutRun');
      expect(track.duration, const Duration(minutes: 4, seconds: 18));
      expect(
        track.artworkUri.toString(),
        'https://lh3.googleusercontent.com/large.jpg',
      );
      expect(track.sourceId, 'ytmusic');
    });

    test('resolveStream uses InnerTube ANDROID_VR then falls back to IOS and Piped', () async {
      final clientsTried = <String>[];
      final mockClient = MockClient((request) async {
        if (request.url.host == 'www.youtube.com' &&
            request.url.path == '/youtubei/v1/player') {
          final body = jsonDecode(request.body) as Map<String, dynamic>;
          final clientName =
              ((body['context'] as Map<String, dynamic>)['client']
                      as Map<String, dynamic>)['clientName']
                  as String;
          clientsTried.add(clientName);
          if (clientName == 'ANDROID_VR') {
            return http.Response(
              jsonEncode({
                'playabilityStatus': {'status': 'LOGIN_REQUIRED'},
              }),
              200,
            );
          }
          return http.Response(
            jsonEncode({
              'playabilityStatus': {'status': 'OK'},
              'streamingData': {
                'adaptiveFormats': [
                  {
                    'itag': 18,
                    'mimeType': 'video/mp4; codecs="avc1.42001E, mp4a.40.2"',
                    'bitrate': 500000,
                    'url': 'https://rr1.googlevideo.com/video.mp4',
                  },
                  {
                    'itag': 249,
                    'mimeType': 'audio/webm; codecs="opus"',
                    'bitrate': 54000,
                    'url': 'https://rr1.googlevideo.com/low.webm',
                  },
                  {
                    'itag': 251,
                    'mimeType': 'audio/webm; codecs="opus"',
                    'bitrate': 142000,
                    'url': 'https://rr1.googlevideo.com/high.webm',
                  },
                ],
              },
            }),
            200,
            headers: const {'content-type': 'application/json; charset=utf-8'},
          );
        }
        return http.Response('unexpected', 500);
      });

      final plugin = YtMusicPlugin(
        httpClient: AllowlistedHttpClient(
          allowedDomains: const {
            'music.youtube.com',
            'www.youtube.com',
            'pipedapi.kavin.rocks',
          },
          inner: mockClient,
        ),
      );

      final resolved = await plugin.resolveStream(
        'MV_3Dpw-BRY',
        preferred: AudioQuality.high,
      );
      expect(clientsTried, ['ANDROID_VR', 'IOS']);
      expect(resolved.url.toString(), 'https://rr1.googlevideo.com/high.webm');
      expect(resolved.codec, 'opus');
      expect(resolved.bitrateKbps, 142);
    });

    test('fetchArtistImage queries WEB_REMIX Artists search and returns best thumbnail URI', () async {
      final mockClient = MockClient((request) async {
        expect(request.url.host, 'music.youtube.com');
        final body = jsonDecode(request.body) as Map<String, dynamic>;
        expect(body['query'], 'A.R. Rahman');
        expect(body['params'], 'EgWKAQIgAWoKEAMQBBAJEAoQBQ==');
        return http.Response(
          jsonEncode({
            'contents': {
              'tabbedSearchResultsRenderer': {
                'tabs': [
                  {
                    'tabRenderer': {
                      'content': {
                        'sectionListRenderer': {
                          'contents': [
                            {
                              'musicCardShelfRenderer': {
                                'title': {
                                  'runs': [
                                    {'text': 'A.R. Rahman'},
                                  ],
                                },
                                'thumbnail': {
                                  'musicThumbnailRenderer': {
                                    'thumbnail': {
                                      'thumbnails': [
                                        {
                                          'url': 'https://lh3.googleusercontent.com/ar-small=w120-h120',
                                        },
                                        {
                                          'url': 'https://lh3.googleusercontent.com/ar-large=w544-h544',
                                        },
                                      ],
                                    },
                                  },
                                },
                              },
                            },
                          ],
                        },
                      },
                    },
                  },
                ],
              },
            },
          }),
          200,
          headers: const {'content-type': 'application/json; charset=utf-8'},
        );
      });

      final plugin = YtMusicPlugin(
        httpClient: AllowlistedHttpClient(
          allowedDomains: const {'music.youtube.com'},
          inner: mockClient,
        ),
      );

      final uri = await plugin.fetchArtistImage('A.R. Rahman');
      expect(
        uri?.toString(),
        'https://lh3.googleusercontent.com/ar-large=w544-h544',
      );
    });

    test(
      'fetchRadioTracks calls Innertube /youtubei/v1/next with RDAMVM<videoId>',
      () async {
        String? seenPlaylistId;
        String? seenVideoId;
        final mockClient = MockClient((request) async {
          if (request.url.path.contains('/youtubei/v1/next')) {
            final body = jsonDecode(request.body) as Map<String, dynamic>;
            seenVideoId = body['videoId'] as String?;
            seenPlaylistId = body['playlistId'] as String?;
            return http.Response(
              jsonEncode({
                'contents': {
                  'singleColumnMusicWatchNextResultsRenderer': {
                    'tabbedRenderer': {
                      'watchNextTabbedResultsRenderer': {
                        'tabs': [
                          {
                            'tabRenderer': {
                              'content': {
                                'musicQueueRenderer': {
                                  'content': {
                                    'playlistPanelRenderer': {
                                      'contents': [
                                        {
                                          'playlistPanelVideoRenderer': {
                                            'videoId': 'seedVid1234',
                                            'title': {
                                              'runs': [
                                                {'text': 'Seed Song'},
                                              ],
                                            },
                                            'longBylineText': {
                                              'runs': [
                                                {'text': 'Seed Artist'},
                                              ],
                                            },
                                          },
                                        },
                                        {
                                          'playlistPanelVideoRenderer': {
                                            'videoId': 'nextVid5678',
                                            'title': {
                                              'runs': [
                                                {'text': 'Midnight Echo'},
                                              ],
                                            },
                                            'longBylineText': {
                                              'runs': [
                                                {'text': 'Timecop1983'},
                                                {'text': ' • '},
                                                {'text': 'Night Drive'},
                                                {'text': ' • '},
                                                {'text': '3:45'},
                                              ],
                                            },
                                            'thumbnail': {
                                              'thumbnails': [
                                                {
                                                  'url': 'https://lh3.googleusercontent.com/echo.jpg',
                                                  'width': 544,
                                                },
                                              ],
                                            },
                                          },
                                        },
                                      ],
                                    },
                                  },
                                },
                              },
                            },
                          },
                        ],
                      },
                    },
                  },
                },
              }),
              200,
              headers: const {
                'content-type': 'application/json; charset=utf-8',
              },
            );
          }
          return http.Response('{}', 404);
        });

        final plugin = YtMusicPlugin(
          httpClient: AllowlistedHttpClient(
            allowedDomains: const {'music.youtube.com'},
            inner: mockClient,
          ),
        );

        final tracks = await plugin.fetchRadioTracks(
          const Track(
            id: 'seedVid1234',
            sourceId: 'ytmusic',
            title: 'Seed Song',
            artist: 'Seed Artist',
          ),
        );
        expect(seenVideoId, 'seedVid1234');
        expect(seenPlaylistId, 'RDAMVMseedVid1234');
        expect(tracks.length, 1);
        expect(tracks.single.id, 'nextVid5678');
        expect(tracks.single.title, 'Midnight Echo');
        expect(tracks.single.artist, 'Timecop1983');
        expect(tracks.single.duration, const Duration(minutes: 3, seconds: 45));
      },
    );

    test('fetchRadioPage forwards hl/gl locale, caches X-Goog-Visitor-Id, parses album pageType, and extracts continuation', () async {
      final seenVisitorHeaders = <String?>[];
      final seenLocales = <(String?, String?)>[];
      final seenContinuations = <String?>[];

      final mockClient = MockClient((request) async {
        if (request.url.host == 'music.youtube.com' &&
            request.url.path == '/youtubei/v1/next') {
          seenVisitorHeaders.add(request.headers['X-Goog-Visitor-Id']);
          final body = jsonDecode(request.body) as Map<String, dynamic>;
          final client =
              (body['context'] as Map<String, dynamic>)['client']
                  as Map<String, dynamic>;
          seenLocales.add((client['hl']?.toString(), client['gl']?.toString()));
          seenContinuations.add(body['continuation']?.toString());

          final isSecondPage = body['continuation'] == 'radio_cont_token_1';
          return http.Response(
            jsonEncode({
              'contents': {
                'singleColumnMusicWatchNextResultsRenderer': {
                  'tabbedRenderer': {
                    'watchNextTabbedResultsRenderer': {
                      'tabs': [
                        {
                          'tabRenderer': {
                            'content': {
                              'musicQueueRenderer': {
                                'content': {
                                  'playlistPanelRenderer': {
                                    'continuations': [
                                      {
                                        'nextRadioContinuationData': {
                                          'continuation': isSecondPage
                                              ? 'radio_cont_token_2'
                                              : 'radio_cont_token_1',
                                        },
                                      },
                                    ],
                                    'contents': [
                                      {
                                        'playlistPanelVideoRenderer': {
                                          'videoId': isSecondPage
                                              ? 'vidPageTwo2'
                                              : 'vidPageOne1',
                                          'title': {
                                            'runs': [
                                              {
                                                'text': isSecondPage
                                                    ? 'Second Wave'
                                                    : 'Pavazha Malli',
                                              },
                                            ],
                                          },
                                          'longBylineText': {
                                            'runs': [
                                              {'text': 'Sai Abhyankkar'},
                                              {'text': ' • '},
                                              {
                                                'text': 'Think Indie',
                                                'navigationEndpoint': {
                                                  'browseEndpoint': {
                                                    'browseId': 'MPREb_1',
                                                    'browseEndpointContextSupportedConfigs': {
                                                      'browseEndpointContextMusicConfig':
                                                          {
                                                            'pageType': 'MUSIC_PAGE_TYPE_ALBUM',
                                                          },
                                                    },
                                                  },
                                                },
                                              },
                                              {'text': ' • '},
                                              {'text': '2025'},
                                            ],
                                          },
                                          'lengthText': {
                                            'runs': [
                                              {'text': '3:28'},
                                            ],
                                          },
                                        },
                                      },
                                    ],
                                  },
                                },
                              },
                            },
                          },
                        },
                      ],
                    },
                  },
                },
              },
            }),
            200,
            headers: const {
              'content-type': 'application/json; charset=utf-8',
              'x-goog-visitor-id': 'CgtcachedVisitor123',
            },
          );
        }
        return http.Response('{}', 404);
      });

      final plugin = YtMusicPlugin(
        hl: 'ta',
        gl: 'IN',
        httpClient: AllowlistedHttpClient(
          allowedDomains: const {'music.youtube.com'},
          inner: mockClient,
        ),
      );

      const seed = Track(
        id: 'seedVid9999',
        sourceId: 'ytmusic',
        title: 'Seed',
        artist: 'Artist',
      );

      final page1 = await plugin.fetchRadioPage(seed);
      expect(page1.tracks, hasLength(1));
      expect(page1.tracks.single.album, 'Think Indie');
      expect(
        page1.tracks.single.duration,
        const Duration(minutes: 3, seconds: 28),
      );
      expect(page1.continuation, 'radio_cont_token_1');

      final page2 = await plugin.fetchRadioPage(
        seed,
        continuation: page1.continuation,
      );
      expect(page2.tracks, hasLength(1));
      expect(page2.tracks.single.id, 'vidPageTwo2');
      expect(page2.continuation, 'radio_cont_token_2');

      expect(seenLocales, [('ta', 'IN'), ('ta', 'IN')]);
      expect(seenVisitorHeaders, [null, 'CgtcachedVisitor123']);
      expect(seenContinuations, [null, 'radio_cont_token_1']);
    });

    test('YouTubeCipherSolver extracts sts and applies n-transform via jsEvaluator', () async {
      const baseJs = '''
var ab={c1:function(a){a.reverse()},c2:function(a,b){a.splice(0,b)},c3:function(a,b){var c=a[0];a[0]=a[b%a.length];a[b%a.length]=c}};
var sigFn=function(a){a=a.split("");ab.c1(a);ab.c2(a,1);return a.join("")};
var nFn=function(a){return a+"_ok"};
if(b=c.get("n"))&&(b=nFn(b),c.set("n",b));
signatureTimestamp:20123
''';
      final mockClient = MockClient((request) async {
        if (request.url.path == '/embed/vidCipherN1') {
          return http.Response(
            '{"PLAYER_JS_URL":"/s/player/abc12345/base.js"}',
            200,
          );
        }
        if (request.url.path == '/s/player/abc12345/base.js') {
          return http.Response(baseJs, 200);
        }
        return http.Response('{}', 404);
      });

      final solver = YouTubeCipherSolver(
        httpClient: AllowlistedHttpClient(
          allowedDomains: const {'www.youtube.com'},
          inner: mockClient,
        ),
        jsEvaluator: (fnSource, nValue) async {
          expect(fnSource, contains('nFn'));
          return '${nValue}_dec';
        },
      );

      final sts = await solver.resolveSignatureTimestamp('vidCipherN1');
      expect(sts, 20123);

      final directOut = await solver.transformStreamUrl(
        videoId: 'vidCipherN1',
        url: Uri.parse(
          'https://rr1.googlevideo.com/videoplayback?n=rawN&itag=251',
        ),
      );
      expect(directOut.queryParameters['n'], 'rawN_dec');

      final cipherOut = await solver.decipherFormatUrl(
        videoId: 'vidCipherN1',
        signatureCipher: 's=ABCD&sp=sig&url=https%3A%2F%2Frr1.googlevideo.com%2Fvideoplayback%3Fn%3DrawN2%26itag%3D251',
      );
      expect(cipherOut?.queryParameters['sig'], 'CBA');
      expect(cipherOut?.queryParameters['n'], 'rawN2_dec');
    });

    test('YtMusicPlugin sends client headers, visitorData, sts, cooldowns, and prefixed IDs', () async {
      final playerRequests = <Map<String, dynamic>>[];
      final mockClient = MockClient((request) async {
        if (request.url.host == 'music.youtube.com' &&
            request.url.path == '/youtubei/v1/search') {
          return http.Response(
            jsonEncode({
              'responseContext': {'visitorData': 'CgtVis123'},
              'contents': {
                'tabbedSearchResultsRenderer': {
                  'tabs': [
                    {
                      'tabRenderer': {
                        'content': {
                          'sectionListRenderer': {
                            'contents': [
                              {
                                'musicShelfRenderer': {
                                  'contents': [
                                    {
                                      'musicResponsiveListItemRenderer': {
                                        'playlistItemData': {
                                          'videoId': 'prefixedId9',
                                        },
                                        'flexColumns': [
                                          {
                                            'musicResponsiveListItemFlexColumnRenderer':
                                                {
                                                  'text': {
                                                    'runs': [
                                                      {'text': 'Test Song'},
                                                    ],
                                                  },
                                                },
                                          },
                                          {
                                            'musicResponsiveListItemFlexColumnRenderer':
                                                {
                                                  'text': {
                                                    'runs': [
                                                      {'text': 'Test Artist'},
                                                      {'text': ' • '},
                                                      {'text': '3:20'},
                                                    ],
                                                  },
                                                },
                                          },
                                        ],
                                      },
                                    },
                                  ],
                                },
                              },
                            ],
                          },
                        },
                      },
                    },
                  ],
                },
              },
            }),
            200,
            headers: const {
              'content-type': 'application/json; charset=utf-8',
              'x-goog-visitor-id': 'CgtVis123',
            },
          );
        }
        if (request.url.path == '/embed/prefixedId9') {
          return http.Response(
            '{"PLAYER_JS_URL":"/s/player/xyz999/base.js","sts":20155}',
            200,
          );
        }
        if (request.url.path == '/s/player/xyz999/base.js') {
          return http.Response('signatureTimestamp:20155', 200);
        }
        if (request.url.path == '/youtubei/v1/player') {
          final body = jsonDecode(request.body) as Map<String, dynamic>;
          final client =
              (body['context'] as Map<String, dynamic>)['client']
                  as Map<String, dynamic>;
          final clientName = client['clientName'].toString();
          playerRequests.add({
            'host': request.url.host,
            'clientName': clientName,
            'clientVersion': client['clientVersion'],
            'xClientName': request.headers['X-YouTube-Client-Name'],
            'xClientVersion': request.headers['X-YouTube-Client-Version'],
            'xVisitor': request.headers['X-Goog-Visitor-Id'],
            'visitorData': client['visitorData'],
            'sts':
                ((body['playbackContext']
                        as Map<String, dynamic>?)?['contentPlaybackContext']
                    as Map<String, dynamic>?)?['signatureTimestamp'],
          });
          if (clientName == 'ANDROID_MUSIC') {
            final expire =
                (DateTime.now().millisecondsSinceEpoch ~/ 1000) + 3600;
            return http.Response(
              jsonEncode({
                'playabilityStatus': {'status': 'OK'},
                'streamingData': {
                  'adaptiveFormats': [
                    {
                      'url':
                          'https://rr2.googlevideo.com/videoplayback?itag=251&expire=$expire',
                      'mimeType': 'audio/webm; codecs="opus"',
                      'bitrate': 160000,
                    },
                  ],
                },
              }),
              200,
            );
          }
          return http.Response(
            jsonEncode({
              'playabilityStatus': {
                'status': 'LOGIN_REQUIRED',
                'reason': 'Bot check',
              },
            }),
            200,
          );
        }
        return http.Response('{}', 404);
      });

      final logs = <String>[];
      final plugin = YtMusicPlugin(
        httpClient: AllowlistedHttpClient(
          allowedDomains: const {'music.youtube.com', 'www.youtube.com'},
          inner: mockClient,
        ),
        onDiagnosticLog: logs.add,
      );

      // Capture visitorData from search first.
      await plugin.searchTracks('test');

      final resolved = await plugin.resolveStream(
        'ytm:https://music.youtube.com/watch?v=prefixedId9&list=PL1',
      );
      expect(resolved.url.host, 'rr2.googlevideo.com');
      // Mobile clients must not leak desktop Origin/Referer headers.
      expect(resolved.headers.containsKey('Origin'), isFalse);
      expect(resolved.headers.containsKey('Referer'), isFalse);
      expect(resolved.headers['User-Agent'], isNotEmpty);

      // ANDROID_MUSIC must target music.youtube.com, not www.youtube.com.
      final androidMusicReq = playerRequests.firstWhere(
        (r) => r['clientName'] == 'ANDROID_MUSIC',
      );
      expect(androidMusicReq['host'], 'music.youtube.com');
      expect(androidMusicReq['xVisitor'], 'CgtVis123');
      expect(androidMusicReq['visitorData'], 'CgtVis123');
      expect(androidMusicReq['xClientName'], isNotNull);
      expect(androidMusicReq['xClientVersion'], isNotNull);

      // Failed clients were logged and placed on cooldown, so cache invalidation
      // + second resolve jumps straight to ANDROID_MUSIC without retrying them.
      expect(logs, isNotEmpty);
      final countBeforeSecond = playerRequests.length;
      plugin.invalidateStreamCache('prefixedId9');
      await plugin.resolveStream('prefixedId9');
      expect(playerRequests.length, countBeforeSecond + 1);
      expect(playerRequests.last['clientName'], 'ANDROID_MUSIC');
    });
  });
}
