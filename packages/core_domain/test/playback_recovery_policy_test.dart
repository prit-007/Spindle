import 'dart:async';

import 'package:core_domain/core_domain.dart';
import 'package:test/test.dart';

void main() {
  group('PlaybackRecoveryPolicy', () {
    test('categorizes HTTP status codes and common exceptions', () {
      expect(
        PlaybackRecoveryPolicy.categorize(
          const PluginNetworkException('unauth', statusCode: 401),
        ),
        FailureCategory.token,
      );
      expect(
        PlaybackRecoveryPolicy.categorize(
          const PluginNetworkException('forbidden', statusCode: 403),
        ),
        FailureCategory.forbidden,
      );
      expect(
        PlaybackRecoveryPolicy.categorize(
          const PluginNetworkException('gone', statusCode: 410),
        ),
        FailureCategory.expired,
      );
      expect(
        PlaybackRecoveryPolicy.categorize(
          const PluginNetworkException('rate limited', statusCode: 429),
        ),
        FailureCategory.rateLimit,
      );
      expect(
        PlaybackRecoveryPolicy.categorize(TimeoutException('timed out')),
        FailureCategory.timeout,
      );
      expect(
        PlaybackRecoveryPolicy.categorize(const FormatException('bad frame')),
        FailureCategory.decoder,
      );
    });

    test('decide chooses refreshUrl, retrySameSource, switchSource, and abort by budget', () {
      const fresh = RecoveryBudget();

      expect(
        PlaybackRecoveryPolicy.decide(FailureCategory.expired, fresh),
        RecoveryAction.refreshUrl,
      );
      expect(
        PlaybackRecoveryPolicy.decide(FailureCategory.timeout, fresh),
        RecoveryAction.retrySameSource,
      );
      expect(
        PlaybackRecoveryPolicy.decide(FailureCategory.forbidden, fresh),
        RecoveryAction.switchSource,
      );

      // Exhausted URL refresh allowance falls back to switching source.
      const noRefreshes = RecoveryBudget(urlRefreshesUsed: 2);
      expect(
        PlaybackRecoveryPolicy.decide(FailureCategory.expired, noRefreshes),
        RecoveryAction.switchSource,
      );

      // Exhausted attempt budget aborts recovery.
      const exhausted = RecoveryBudget(attemptsUsed: 3);
      expect(
        PlaybackRecoveryPolicy.decide(FailureCategory.timeout, exhausted),
        RecoveryAction.abort,
      );

      // Exceeded deadline aborts recovery.
      const timedOut = RecoveryBudget(elapsed: Duration(seconds: 31));
      expect(
        PlaybackRecoveryPolicy.decide(FailureCategory.network, timedOut),
        RecoveryAction.abort,
      );
    });
  });
}
