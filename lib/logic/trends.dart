import '../models/mood_entry.dart';
import 'constants.dart';
import 'date_keys.dart';

export 'constants.dart';

class TrendSummary {
  TrendSummary({
    required this.windowDays,
    required this.entryCount,
    required this.average,
    required this.direction,
    required this.missingDays,
  });

  final int windowDays;
  final int entryCount;

  /// Null when [entryCount] < [kMinEntriesForTrend].
  final double? average;

  /// 'up', 'down', 'steady', or 'unknown' when there is not enough data.
  final String direction;
  final int missingDays;

  bool get sufficient => average != null;
}

/// Builds a summary of the [windowDays] days ending on [todayKey].
TrendSummary summarize(List<MoodEntry> entries, {required String todayKey, int windowDays = 7}) {
  final byKey = {for (final e in entries) e.dateKey: e};
  final window = <MoodEntry>[];
  var key = todayKey;
  for (var i = 0; i < windowDays; i++) {
    final e = byKey[key];
    if (e != null) window.add(e);
    key = previousDateKey(key);
  }
  // window is newest-first.
  final missing = windowDays - window.length;
  if (window.length < kMinEntriesForTrend) {
    return TrendSummary(
      windowDays: windowDays,
      entryCount: window.length,
      average: null,
      direction: 'unknown',
      missingDays: missing,
    );
  }
  final avg = window.map((e) => e.score).reduce((a, b) => a + b) / window.length;

  // Direction: compare the newer half against the older half.
  final half = window.length ~/ 2;
  final newer = window.take(half).map((e) => e.score);
  final older = window.skip(window.length - half).map((e) => e.score);
  final newerAvg = newer.reduce((a, b) => a + b) / half;
  final olderAvg = older.reduce((a, b) => a + b) / half;
  final delta = newerAvg - olderAvg;
  final direction = delta >= 0.75
      ? 'up'
      : delta <= -0.75
          ? 'down'
          : 'steady';

  return TrendSummary(
    windowDays: windowDays,
    entryCount: window.length,
    average: double.parse(avg.toStringAsFixed(2)),
    direction: direction,
    missingDays: missing,
  );
}

/// Number of consecutive days with an entry, ending today (or yesterday, so a
/// streak is not shown as broken before the user has checked in today).
int currentStreak(List<MoodEntry> entries, {required String todayKey}) {
  final keys = entries.map((e) => e.dateKey).toSet();
  var key = keys.contains(todayKey) ? todayKey : previousDateKey(todayKey);
  var streak = 0;
  while (keys.contains(key)) {
    streak++;
    key = previousDateKey(key);
  }
  return streak;
}
