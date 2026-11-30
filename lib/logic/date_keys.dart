/// Date helpers. Mood entries are keyed by the user's *local* calendar date so
/// that a check-in at 11:30 PM in Atlanta belongs to that day, not to the next
/// UTC day.
String dateKeyFor(DateTime localTime) {
  final y = localTime.year.toString().padLeft(4, '0');
  final m = localTime.month.toString().padLeft(2, '0');
  final d = localTime.day.toString().padLeft(2, '0');
  return '$y-$m-$d';
}

/// Parses a yyyy-MM-dd key into a local midnight DateTime. Returns null for
/// malformed keys.
DateTime? parseDateKey(String key) {
  final match = RegExp(r'^(\d{4})-(\d{2})-(\d{2})$').firstMatch(key);
  if (match == null) return null;
  final y = int.parse(match.group(1)!);
  final m = int.parse(match.group(2)!);
  final d = int.parse(match.group(3)!);
  final dt = DateTime(y, m, d);
  if (dt.year != y || dt.month != m || dt.day != d) return null; // e.g. 2026-02-30
  return dt;
}

/// The key for the day before [key].
String previousDateKey(String key) {
  final dt = parseDateKey(key)!;
  // Use calendar arithmetic (not Duration) so DST changes do not skip a day.
  return dateKeyFor(DateTime(dt.year, dt.month, dt.day - 1));
}
