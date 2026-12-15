import 'package:core_domain/src/errors/playback_recovery_policy.dart';

/// Structured three-part user-facing error copy:
/// 1) [whatHappened]
/// 2) [why]
/// 3) [action]
final class UserFacingError {
  const UserFacingError({
    required this.whatHappened,
    required this.why,
    required this.action,
  });

  final String whatHappened;
  final String why;
  final String action;

  String get summary => '$whatHappened $why $action';
}

/// Centralized user-facing error copy for every [FailureCategory].
abstract final class ErrorCopy {
  static const Map<FailureCategory, UserFacingError> byCategory = {
    FailureCategory.token: UserFacingError(
      whatHappened: "Couldn't play this track.",
      why: 'Your session token has expired or is missing.',
      action: 'Sign in again in Sources.',
    ),
    FailureCategory.forbidden: UserFacingError(
      whatHappened: "This source blocked the request.",
      why: 'Access was denied by the server or plugin allowlist.',
      action: 'Check your account permissions or plugin settings.',
    ),
    FailureCategory.expired: UserFacingError(
      whatHappened: 'The audio link expired.',
      why: 'Temporary stream URLs time out after a while.',
      action: 'Tap Retry to fetch a fresh link.',
    ),
    FailureCategory.timeout: UserFacingError(
      whatHappened: 'The connection timed out.',
      why: 'The server took too long to respond.',
      action: 'Check your connection and try again.',
    ),
    FailureCategory.rateLimit: UserFacingError(
      whatHappened: 'Too many requests right now.',
      why: 'The source is temporarily limiting traffic.',
      action: 'Wait a moment or switch to another source.',
    ),
    FailureCategory.network: UserFacingError(
      whatHappened: "Couldn't reach this source.",
      why: 'No working network connection or the server is down.',
      action: 'Check your internet connection and retry.',
    ),
    FailureCategory.decoder: UserFacingError(
      whatHappened: "Couldn't decode this audio file.",
      why: 'The file may be damaged or in an unsupported format.',
      action: 'Try another version or skip to the next track.',
    ),
    FailureCategory.unavailable: UserFacingError(
      whatHappened: 'This track is no longer available.',
      why: 'It may have been moved, deleted, or removed from the source.',
      action: 'Rescan your library or try another source.',
    ),
    FailureCategory.unknown: UserFacingError(
      whatHappened: 'Playback ran into an unexpected problem.',
      why: 'The source returned an unrecognized error.',
      action: 'Try again or switch to another source.',
    ),
  };

  static UserFacingError forCategory(FailureCategory category) =>
      byCategory[category] ?? byCategory[FailureCategory.unknown]!;

  static UserFacingError fromError(Object error) =>
      forCategory(PlaybackRecoveryPolicy.categorize(error));
}
