import 'package:flutter_test/flutter_test.dart';
import 'package:talker/talker.dart';

import 'package:app_ui/src/logging/app_logger.dart';

void main() {
  group('AppLogger', () {
    test('captures messages at the requested level', () {
      final logger = AppLogger();

      logger.info('Playback started');
      logger.warning('Queue is empty');
      logger.error('Decode failed');

      expect(logger.count, 3);
      final levels = logger.history.map((e) => e.logLevel).toList();
      expect(levels, contains(LogLevel.info));
      expect(levels, contains(LogLevel.warning));
      expect(levels, contains(LogLevel.error));
    });

    test('history is newest first', () {
      final logger = AppLogger();

      logger.info('first');
      logger.info('second');

      expect(logger.history.first.message, 'second');
      expect(logger.history.last.message, 'first');
    });

    test('history is unmodifiable', () {
      final logger = AppLogger();
      logger.info('first');

      expect(() => logger.history.add(TalkerData('x')), throwsUnsupportedError);
    });

    test('clear removes every record', () {
      final logger = AppLogger();
      logger.info('first');
      logger.info('second');

      logger.clear();

      expect(logger.count, 0);
      expect(logger.history, isEmpty);
    });

    test('handle records an exception and its stack trace', () {
      final logger = AppLogger();
      final error = FormatException('boom');
      final stack = StackTrace.current;

      logger.handle(error, stack, 'while playing');

      expect(logger.count, 1);
      final record = logger.history.first;
      expect(record.exception, error);
      expect(record.stackTrace, stack);
      expect(record.logLevel, LogLevel.error);
    });

    test('handle records an Error on the error field', () {
      final logger = AppLogger();
      final error = StateError('boom');

      logger.handle(error, StackTrace.current, 'while playing');

      expect(logger.count, 1);
      final record = logger.history.first;
      expect(record.error, error);
      expect(record.logLevel, LogLevel.error);
    });

    test('disabled logger does not record', () {
      final logger = AppLogger();
      logger.enabled = false;

      logger.info('ignored');

      expect(logger.count, 0);
      logger.enabled = true;
      logger.info('captured');
      expect(logger.count, 1);
    });

    test('maxHistoryItems caps retained records', () {
      final logger = AppLogger();
      logger.maxHistoryItems = 2;

      logger.info('one');
      logger.info('two');
      logger.info('three');

      expect(logger.count, 2);
    });

    test('redacts secrets from captured messages', () {
      final logger = AppLogger();

      logger.info('Authorization: Bearer abc123def');

      final message = logger.history.first.message ?? '';
      expect(message, isNot(contains('abc123def')));
      expect(message, contains('[REDACTED]'));
    });

    test('levelCounts reports how many records exist per level', () {
      final logger = AppLogger();
      logger.info('a');
      logger.info('b');
      logger.warning('c');

      expect(logger.levelCounts[LogLevel.info], 2);
      expect(logger.levelCounts[LogLevel.warning], 1);
      expect(logger.levelCounts[LogLevel.error], 0);
    });

    test('tagged records carry their source tag', () {
      final logger = AppLogger();

      logger.tagged('playback', 'Track changed', logLevel: LogLevel.info);

      final record = logger.history.first;
      expect(record.key, 'playback');
      expect(record.logLevel, LogLevel.info);
      expect(record.message, 'Track changed');
    });

    test('buildExportText includes device info, level counts and records', () {
      final logger = AppLogger();
      logger.info('Playback started');

      final text = logger.buildExportText();

      expect(text, contains('Playback started'));
      expect(text, contains('Records: 1'));
      expect(text, contains('Platform:'));
      expect(text, contains('Renderer:'));
      expect(text, contains('INFO 1'));
    });

    test('buildExportText redacts secrets found in error details', () {
      final logger = AppLogger();
      logger.handle(
        StateError('request failed with token=supersecretvalue'),
        StackTrace.current,
        'while playing',
      );

      final text = logger.buildExportText();

      expect(text, isNot(contains('supersecretvalue')));
      expect(text, contains('while playing'));
    });

    test('buildExportText can export an explicit subset of records', () {
      final logger = AppLogger();
      logger.info('kept');
      logger.warning('dropped');

      final text = logger.buildExportText(
        records: logger.history.where((e) => e.logLevel == LogLevel.info),
      );

      expect(text, contains('kept'));
      expect(text, isNot(contains('dropped')));
      expect(text, contains('Records: 1'));
    });

    test('kind logs structured subsystem tag resolved by kindOf', () {
      final logger = AppLogger();
      logger.kind(LogKind.playback, 'Started track');

      final record = logger.history.first;
      expect(record.key, 'playback');
      expect(AppLogger.kindOf(record), LogKind.playback);
    });

    test(
      'buildExportText bounds output by maxChars and omits oldest events',
      () {
        final logger = AppLogger();
        for (var i = 0; i < 20; i++) {
          logger.info('event-$i-payload-data');
        }

        final text = logger.buildExportText(maxChars: 360);

        expect(text.length, lessThanOrEqualTo(360));
        expect(text, contains('--- older events omitted ---'));
        expect(text, contains('event-19-payload-data'));
        expect(text, isNot(contains('event-0-payload-data')));
      },
    );
  });
}
