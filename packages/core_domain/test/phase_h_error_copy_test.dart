import 'dart:async';

import 'package:core_domain/core_domain.dart';
import 'package:test/test.dart';

void main() {
  test(
    'H3: every FailureCategory maps to a non-empty 3-part UserFacingError',
    () {
      for (final category in FailureCategory.values) {
        final copy = ErrorCopy.forCategory(category);
        expect(copy.whatHappened, isNotEmpty, reason: category.name);
        expect(copy.why, isNotEmpty, reason: category.name);
        expect(copy.action, isNotEmpty, reason: category.name);
        expect(copy.summary, isNot(contains('Exception')));
        expect(copy.summary, isNot(contains('StackTrace')));
      }
    },
  );

  test('H3: ErrorCopy.fromError hides raw exception text', () {
    final copy = ErrorCopy.fromError(
      TimeoutException('RAW_SOCKET_ADDR_10.0.0.1:8080'),
    );
    expect(copy.whatHappened, 'The connection timed out.');
    expect(copy.summary, isNot(contains('RAW_SOCKET_ADDR')));
    expect(copy.summary, isNot(contains('10.0.0.1')));
  });
}
