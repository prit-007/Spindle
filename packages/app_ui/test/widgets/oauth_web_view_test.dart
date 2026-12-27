import 'dart:async';

import 'package:app_ui/src/widgets/oauth_web_view.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('resolveOAuthRedirect', () {
    test('returns null for null url', () {
      expect(resolveOAuthRedirect(null), isNull);
    });

    test('returns null for empty url', () {
      expect(resolveOAuthRedirect(''), isNull);
    });

    test('returns null for url without oauth params', () {
      expect(resolveOAuthRedirect('https://example.com/page'), isNull);
    });

    test('returns url with code query param', () {
      final url = 'https://example.com/callback?code=abc123';
      expect(resolveOAuthRedirect(url)?.queryParameters['code'], 'abc123');
    });

    test('returns url with access_token query param', () {
      final url = 'https://example.com/callback?access_token=tok';
      expect(resolveOAuthRedirect(url)?.queryParameters['access_token'],
          'tok');
    });

    test('returns url with error query param', () {
      final url = 'https://example.com/callback?error=denied';
      expect(resolveOAuthRedirect(url)?.queryParameters['error'], 'denied');
    });
  });

  group('OAuthWebView', () {
    testWidgets('creates widget with correct properties', (tester) async {
      final completer = Completer<Uri?>();

      final widget = OAuthWebView(
        initialUrl:
            Uri.parse('https://accounts.youtube.com/o/oauth2/v2/auth'),
        completer: completer,
      );

      expect(widget.initialUrl,
          Uri.parse('https://accounts.youtube.com/o/oauth2/v2/auth'));
      expect(widget.completer, completer);
    });
  });
}
