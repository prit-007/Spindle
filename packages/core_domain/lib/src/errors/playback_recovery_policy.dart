import 'dart:async';

import 'package:core_domain/src/errors/domain_exception.dart';

/// Categorised playback/resolution failure kind (P2.2).
enum FailureCategory {
  token,
  forbidden,
  expired,
  timeout,
  rateLimit,
  network,
  decoder,
  unavailable,
  unknown,
}

/// Pure policy decision returned by [PlaybackRecoveryPolicy.decide].
enum RecoveryAction {
  retrySameSource,
  refreshUrl,
  switchSource,
  abort,
}

/// Bounded budget for stream resolution and playback recovery (P2.1).
class RecoveryBudget {
  /// Creates a recovery budget with conservative defaults.
  const RecoveryBudget({
    this.maxRequests = 2,
    this.maxAttempts = 3,
    this.maxUrlRefreshes = 2,
    this.deadline = const Duration(seconds: 30),
    this.requestsUsed = 0,
    this.attemptsUsed = 0,
    this.urlRefreshesUsed = 0,
    this.elapsed = Duration.zero,
  });

  final int maxRequests;
  final int maxAttempts;
  final int maxUrlRefreshes;
  final Duration deadline;
  final int requestsUsed;
  final int attemptsUsed;
  final int urlRefreshesUsed;
  final Duration elapsed;

  /// Whether any hard budget limit has been reached.
  bool get isExhausted =>
      requestsUsed >= maxRequests ||
      attemptsUsed >= maxAttempts ||
      elapsed >= deadline;

  /// Whether another URL/token refresh is allowed under the current budget.
  bool get canRefreshUrl =>
      !isExhausted && urlRefreshesUsed < maxUrlRefreshes;

  /// Returns a copy with updated counters.
  RecoveryBudget copyWith({
    int? requestsUsed,
    int? attemptsUsed,
    int? urlRefreshesUsed,
    Duration? elapsed,
  }) => RecoveryBudget(
    maxRequests: maxRequests,
    maxAttempts: maxAttempts,
    maxUrlRefreshes: maxUrlRefreshes,
    deadline: deadline,
    requestsUsed: requestsUsed ?? this.requestsUsed,
    attemptsUsed: attemptsUsed ?? this.attemptsUsed,
    urlRefreshesUsed: urlRefreshesUsed ?? this.urlRefreshesUsed,
    elapsed: elapsed ?? this.elapsed,
  );

  /// Records one outbound resolution request.
  RecoveryBudget recordRequest({Duration? elapsed}) =>
      copyWith(requestsUsed: requestsUsed + 1, elapsed: elapsed);

  /// Records one recovery attempt.
  RecoveryBudget recordAttempt({Duration? elapsed}) =>
      copyWith(attemptsUsed: attemptsUsed + 1, elapsed: elapsed);

  /// Records one URL/token refresh.
  RecoveryBudget recordUrlRefresh({Duration? elapsed}) =>
      copyWith(urlRefreshesUsed: urlRefreshesUsed + 1, elapsed: elapsed);
}

/// Pure-Dart failure categorisation and bounded recovery policy (P2.1/P2.2).
abstract final class PlaybackRecoveryPolicy {
  /// Categorises a thrown [error] into a [FailureCategory].
  static FailureCategory categorize(Object error) {
    if (error is TimeoutException) return FailureCategory.timeout;
    if (error is FormatException) return FailureCategory.decoder;
    if (error is TrackNotFoundException) return FailureCategory.unavailable;
    if (error is PluginSecurityException) return FailureCategory.forbidden;
    if (error is PluginNetworkException) {
      return switch (error.statusCode) {
        401 => FailureCategory.token,
        403 => FailureCategory.forbidden,
        404 => FailureCategory.unavailable,
        408 || 504 => FailureCategory.timeout,
        410 => FailureCategory.expired,
        429 => FailureCategory.rateLimit,
        final code? when code >= 500 => FailureCategory.network,
        _ => FailureCategory.network,
      };
    }
    return FailureCategory.unknown;
  }

  /// Decides the next [RecoveryAction] given [category] and [budget].
  static RecoveryAction decide(
    FailureCategory category,
    RecoveryBudget budget,
  ) {
    if (budget.isExhausted) return RecoveryAction.abort;
    return switch (category) {
      FailureCategory.token || FailureCategory.expired =>
        budget.canRefreshUrl
            ? RecoveryAction.refreshUrl
            : RecoveryAction.switchSource,
      FailureCategory.timeout || FailureCategory.network =>
        budget.attemptsUsed == 0
            ? RecoveryAction.retrySameSource
            : RecoveryAction.switchSource,
      FailureCategory.forbidden ||
      FailureCategory.rateLimit ||
      FailureCategory.decoder ||
      FailureCategory.unavailable ||
      FailureCategory.unknown => RecoveryAction.switchSource,
    };
  }
}
