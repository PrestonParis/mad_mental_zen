// Unit tests for the server-side helpers (no emulator needed).
import { test } from "node:test";
import assert from "node:assert/strict";
import { decideReminder, localParts } from "../reminderPolicy.js";
import { computeStats, previousKey } from "../stats.js";

const s = { enabled: true, quietStartHour: 22, quietEndHour: 7, dailyCap: 1 };

test("reminder policy matches the Dart version", () => {
  assert.equal(decideReminder({ settings: s, localHour: 20, deliveredToday: 0, checkedInToday: false }).reason, "ok");
  assert.equal(decideReminder({ settings: s, localHour: 23, deliveredToday: 0, checkedInToday: false }).reason, "quiet_hours");
  assert.equal(decideReminder({ settings: s, localHour: 20, deliveredToday: 1, checkedInToday: false }).reason, "daily_cap");
  assert.equal(decideReminder({ settings: s, localHour: 20, deliveredToday: 0, checkedInToday: true }).reason, "already_checked_in");
  assert.equal(decideReminder({ settings: { ...s, enabled: false }, localHour: 20, deliveredToday: 0, checkedInToday: false }).reason, "disabled");
});

test("localParts uses the user's timezone and falls back to UTC", () => {
  const t = new Date("2026-12-02T03:30:00Z"); // 10:30 PM Dec 1 in New York
  assert.deepEqual(localParts(t, "America/New_York"), { dateKey: "2026-12-01", hour: 22 });
  assert.deepEqual(localParts(t, "Not/AZone"), { dateKey: "2026-12-02", hour: 3 });
});

test("stats: streak, minimum-sample average", () => {
  assert.equal(previousKey("2027-01-01"), "2026-12-31");
  const e = ["2026-12-01", "2026-11-30", "2026-11-29"].map((k) => ({ dateKey: k, score: 4 }));
  assert.deepEqual(computeStats(e, "2026-12-01"), { totalEntries: 3, currentStreak: 3, last7Count: 3, last7Average: null });
  const five = [1, 2, 3, 4, 5].map((i) => ({ dateKey: `2026-12-0${i}`, score: 3 }));
  assert.equal(computeStats(five, "2026-12-05").last7Average, 3);
});
