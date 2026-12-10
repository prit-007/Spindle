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
  });
}
