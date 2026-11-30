// Pure helpers for the server-computed mood stats.
export function previousKey(key) {
  const [y, m, d] = key.split("-").map(Number);
  const dt = new Date(Date.UTC(y, m - 1, d - 1));
  return dt.toISOString().slice(0, 10);
}

/** Streak of consecutive dated entries ending at todayKey (or the day before). */
export function streak(keys, todayKey) {
  const set = new Set(keys);
  let k = set.has(todayKey) ? todayKey : previousKey(todayKey);
  let n = 0;
  while (set.has(k)) { n++; k = previousKey(k); }
  return n;
}

export function computeStats(entries, todayKey) {
  // entries: [{ dateKey, score }]
  const keys = entries.map((e) => e.dateKey);
  const last7 = [];
  let k = todayKey;
  const byKey = new Map(entries.map((e) => [e.dateKey, e.score]));
  for (let i = 0; i < 7; i++) {
    if (byKey.has(k)) last7.push(byKey.get(k));
    k = previousKey(k);
  }
  return {
    totalEntries: entries.length,
    currentStreak: streak(keys, todayKey),
    last7Count: last7.length,
    // Same minimum-sample rule as the app (kMinEntriesForTrend = 5).
    last7Average: last7.length >= 5 ? Math.round((last7.reduce((a, b) => a + b, 0) / last7.length) * 100) / 100 : null,
  };
}
