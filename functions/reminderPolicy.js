// Server copy of lib/logic/reminder_policy.dart (keep the two in sync; both
// are covered by tests). Returns { deliver, reason }.
export function isQuietHour(settings, hour) {
  const { quietStartHour: s = 22, quietEndHour: e = 7 } = settings;
  if (s === e) return false;
  if (s < e) return hour >= s && hour < e;
  return hour >= s || hour < e;
}

export function decideReminder({ settings = {}, localHour, deliveredToday, checkedInToday }) {
  if (settings.enabled === false) return { deliver: false, reason: "disabled" };
  if (isQuietHour(settings, localHour)) return { deliver: false, reason: "quiet_hours" };
  if (checkedInToday) return { deliver: false, reason: "already_checked_in" };
  if (deliveredToday >= (settings.dailyCap ?? 1)) return { deliver: false, reason: "daily_cap" };
  return { deliver: true, reason: "ok" };
}

/** Local date key (yyyy-MM-dd) and hour for an IANA timezone. */
export function localParts(date, timeZone) {
  let tz = timeZone || "UTC";
  try {
    new Intl.DateTimeFormat("en-US", { timeZone: tz });
  } catch {
    tz = "UTC"; // unknown timezone string from the client: fall back safely
  }
  const parts = Object.fromEntries(
    new Intl.DateTimeFormat("en-CA", {
      timeZone: tz, year: "numeric", month: "2-digit", day: "2-digit", hour: "2-digit", hourCycle: "h23",
    }).formatToParts(date).map((p) => [p.type, p.value]),
  );
  return { dateKey: `${parts.year}-${parts.month}-${parts.day}`, hour: Number(parts.hour) };
}
