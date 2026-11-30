import 'package:flutter_test/flutter_test.dart';
import 'package:mental_zen/logic/trends.dart';
import 'package:mental_zen/models/mood_entry.dart';

List<MoodEntry> days(List<int?> scoresNewestFirst, {String from = '2026-12-10'}) {
  final out = <MoodEntry>[];
  var d = DateTime.parse(from);
  for (final s in scoresNewestFirst) {
    final key = '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
    if (s != null) out.add(MoodEntry(dateKey: key, score: s));
    d = DateTime(d.year, d.month, d.day - 1);
  }
  return out;
}

void main() {
  group('summarize', () {
    test('no data -> insufficient, unknown direction (empty state)', () {
      final t = summarize([], todayKey: '2026-12-10');
      expect(t.sufficient, isFalse);
      expect(t.direction, 'unknown');
      expect(t.missingDays, 7);
    });
    test('4 entries is below the minimum (boundary)', () {
      final t = summarize(days([3, 3, 3, 3]), todayKey: '2026-12-10');
      expect(t.sufficient, isFalse);
      expect(t.entryCount, 4);
    });
    test('exactly 5 entries is enough (boundary)', () {
      final t = summarize(days([3, 3, 3, 3, 3]), todayKey: '2026-12-10');
      expect(t.sufficient, isTrue);
      expect(t.average, 3.0);
      expect(t.missingDays, 2);
    });
    test('missing days are counted, not filled in', () {
      final t = summarize(days([4, null, 4, 4, null, 4, 4]), todayKey: '2026-12-10');
      expect(t.entryCount, 5);
      expect(t.missingDays, 2);
      expect(t.average, 4.0);
    });
    test('direction up / down / steady', () {
      expect(summarize(days([5, 5, 5, 3, 2, 2, 2]), todayKey: '2026-12-10').direction, 'up');
      expect(summarize(days([1, 2, 2, 3, 4, 4, 4]), todayKey: '2026-12-10').direction, 'down');
      expect(summarize(days([3, 3, 4, 3, 3, 3, 4]), todayKey: '2026-12-10').direction, 'steady');
    });
    test('entries outside the window are ignored', () {
      final t = summarize(days([5, 5, 5, 5, 5, 5, 5, 1, 1, 1]), todayKey: '2026-12-10');
      expect(t.average, 5.0);
    });
  });

  group('currentStreak', () {
    test('counts consecutive days ending today', () {
      expect(currentStreak(days([3, 3, 3, null, 3]), todayKey: '2026-12-10'), 3);
    });
    test('not broken before today\'s check-in', () {
      expect(currentStreak(days([3, 3], from: '2026-12-09'), todayKey: '2026-12-10'), 2);
    });
    test('zero when there is no recent entry', () {
      expect(currentStreak(days([3], from: '2026-12-05'), todayKey: '2026-12-10'), 0);
    });
  });
}
