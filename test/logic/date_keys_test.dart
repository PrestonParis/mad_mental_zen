import 'package:flutter_test/flutter_test.dart';
import 'package:mental_zen/logic/date_keys.dart';

void main() {
  group('dateKeyFor', () {
    test('uses the local calendar date, zero-padded', () {
      expect(dateKeyFor(DateTime(2026, 3, 7, 23, 59)), '2026-03-07');
    });
    test('late-night check-in stays on the same local day (boundary)', () {
      expect(dateKeyFor(DateTime(2026, 12, 31, 23, 59, 59)), '2026-12-31');
      expect(dateKeyFor(DateTime(2027, 1, 1, 0, 0, 0)), '2027-01-01');
    });
  });

  group('parseDateKey', () {
    test('round-trips', () => expect(dateKeyFor(parseDateKey('2026-02-28')!), '2026-02-28'));
    test('rejects malformed and impossible dates (invalid input)', () {
      expect(parseDateKey('2026-2-28'), isNull);
      expect(parseDateKey('2026-02-30'), isNull);
      expect(parseDateKey('hello'), isNull);
    });
  });

  group('previousDateKey', () {
    test('crosses month and year boundaries', () {
      expect(previousDateKey('2026-03-01'), '2026-02-28');
      expect(previousDateKey('2028-03-01'), '2028-02-29'); // leap year
      expect(previousDateKey('2027-01-01'), '2026-12-31');
    });
    test('does not skip a day across the US DST change', () {
      expect(previousDateKey('2026-03-09'), '2026-03-08');
      expect(previousDateKey('2026-11-02'), '2026-11-01');
    });
  });
}
