import 'package:flutter_test/flutter_test.dart';

import 'package:app_ui/src/logging/log_redaction.dart';

void main() {
  group('redactSecrets', () {
    test('masks the value of an Authorization bearer header', () {
      expect(
        redactSecrets('Authorization: Bearer abc123DEF.ghi-jkl'),
        'Authorization: Bearer [REDACTED]',
      );
    });

    test('masks a bare bearer token', () {
      final redacted = redactSecrets('sent Bearer sk_live_1234');

      expect(redacted, isNot(contains('sk_live_1234')));
      expect(redacted, contains('[REDACTED]'));
    });

    test('masks sensitive key/value pairs', () {
      expect(
        redactSecrets('api_key=abcdef123456'),
        isNot(contains('abcdef123456')),
      );
      expect(
        redactSecrets('{"password": "hunter2"}'),
        isNot(contains('hunter2')),
      );
      expect(redactSecrets('refresh_token: xyz987'), isNot(contains('xyz987')));
      expect(redactSecrets('session_secret=s3cr3t'), isNot(contains('s3cr3t')));
    });

    test('masks sensitive query parameters but keeps harmless ones', () {
      final redacted = redactSecrets('https://host/path?token=abc&page=2');

      expect(redacted, isNot(contains('token=abc')));
      expect(redacted, contains('page=2'));
    });

    test('masks a decryption key flag', () {
      final redacted = redactSecrets('-decryption_key 9f8e7d');

      expect(redacted, isNot(contains('9f8e7d')));
      expect(redacted, contains('[REDACTED]'));
    });

    test('masks cookies', () {
      final redacted = redactSecrets('Cookie: session=abc123; Path=/');

      expect(redacted, isNot(contains('abc123')));
    });

    test('leaves ordinary messages untouched', () {
      const message = 'Playback started for track 42';

      expect(redactSecrets(message), message);
    });

    test('does not mask words that merely contain a sensitive key', () {
      const message = 'Tokenizer warm-up finished';

      expect(redactSecrets(message), message);
    });

    test('fast-paths short and separator-free strings unchanged', () {
      expect(redactSecrets('ok'), 'ok');
      expect(
        redactSecrets('tokenvaluewithoutseparator'),
        'tokenvaluewithoutseparator',
      );
    });
  });

  group('firstStackFrames', () {
    test('returns an empty string when there is no stack', () {
      expect(firstStackFrames(null), '');
    });

    test('returns at most the requested number of frames', () {
      final frames = firstStackFrames(StackTrace.current, count: 2);

      expect(frames, startsWith(' at '));
      expect(' < '.allMatches(frames).length, 1);
    });

    test('redacts secrets inside frames', () {
      final stack = StackTrace.fromString(
        '#0  load (Authorization: Bearer topsecret)',
      );

      expect(firstStackFrames(stack), isNot(contains('topsecret')));
    });
  });
}
