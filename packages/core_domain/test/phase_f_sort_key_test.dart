import 'package:core_domain/core_domain.dart';
import 'package:test/test.dart';

void main() {
  group('computeTrackSortKey', () {
    test('maps ASCII Latin letters to uppercase A-Z', () {
      expect(computeTrackSortKey('alpha'), 'A');
      expect(computeTrackSortKey('Zebra'), 'Z');
      expect(computeTrackSortKey('  "hello"'), 'H');
    });

    test('folds accented Latin characters to base A-Z', () {
      expect(computeTrackSortKey('Été'), 'E');
      expect(computeTrackSortKey('über'), 'U');
      expect(computeTrackSortKey('ñandú'), 'N');
    });

    test('transliterates Devanagari and Gujarati initials to A-Z', () {
      expect(computeTrackSortKey('कबीरा'), 'K');
      expect(computeTrackSortKey('अमर'), 'A');
      expect(computeTrackSortKey('કેસરિયા'), 'K');
      expect(computeTrackSortKey('મન'), 'M');
    });

    test('maps digits, empty strings, and unknown scripts to #', () {
      expect(computeTrackSortKey(''), '#');
      expect(computeTrackSortKey('   '), '#');
      expect(computeTrackSortKey('24K Magic'), '#');
      expect(computeTrackSortKey('東京'), '#');
    });
  });
}
