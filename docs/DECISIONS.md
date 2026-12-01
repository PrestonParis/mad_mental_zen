# Must-Solve Challenge Decision Records

Each record covers the problem, measurable acceptance criteria, the options compared, the decision, and the evidence trail (code → commit → test → screenshot or demo).

Commit hashes are from the local history. Once the repository is on GitHub they become links at `/commit/<hash>`.

---

## MS-1 · Secure, private data storage

**Problem.** Journal entries and moods are among the most sensitive data a student has. Another account, a signed-out client, or a buggy client must never be able to read or overwrite them.

**Acceptance criteria**
- Account B cannot get, list, write or delete any document under `users/A/...`. The attempt returns `permission-denied`.
- Signed-out clients can read nothing private.
- A user cannot promote themselves to `admin`.
- Malformed writes are rejected server-side: a score outside 1–5, a date key that doesn't match the document id, or unknown fields.
- A user can delete all of their data.

| Option | Pros | Cons |
|---|---|---|
| **A. Per-user paths + owner-only security rules (chosen)** | Enforced by Firebase on every request whatever the client does; testable with the rules emulator; queries stay simple | Firebase admins (the developer) could technically read data |
| B. Client-side end-to-end encryption of journal text | Even the developer cannot read entries | Key management and recovery are hard (lose the key and the journal is gone); breaks server-side features; too much scope for 2 weeks |

**Decision.** Option A, plus validation in the rules and minimal data. Analytics events never carry text or scores, and AI records only store scores and tags. Option B is listed as future work.

**Evidence**
- Code: [firestore.rules](../firestore.rules), [storage.rules](../storage.rules), and `deleteAllData` in [lib/services/profile_repository.dart](../lib/services/profile_repository.dart).
- Commits: `c637a43` (rules) and `6c5b2a2` (deletion function and tests).
- Tests: `functions/test/rules.test.js` has 12 rules tests, all passing, including "another account cannot read, list, edit or delete Alice's data" and "users cannot promote themselves to admin". The integration test signs up Bob and confirms `permission-denied` on Alice's journal and moods.
- Screenshots: `evidence/E14_second_account_sees_nothing.png` and `E15_deleted_and_signed_out.png`.

---

## MS-2 · Intuitive mood tracking interface

**Problem.** A check-in has to take seconds, work with screen readers and large fonts, and never create two entries for one day.

**Acceptance criteria**
- A check-in takes 2 taps (choose a mood, then save).
- Each option has a spoken label and a tap target of at least 48dp.
- Colour is never the only cue.
- Saving twice on the same local day revises the entry; there are never two documents.
- A save without a mood shows an inline error.
- The local date is used, so 11:30 PM counts as today even when UTC is already tomorrow.

| Option | Pros | Cons |
|---|---|---|
| A. Continuous slider 1–10 | Fine-grained | Hard to operate with TalkBack; false precision; hard to compare across days |
| **B. Five labelled face buttons (chosen)** | One tap; each has a face, a word and a semantics label; easy to compare | Coarser scale |

**Decision.** Option B. The Firestore document id **is** the local date key (`yyyy-MM-dd`), so the same day always overwrites itself.

**Evidence**
- Code: [lib/widgets/mood_scale.dart](../lib/widgets/mood_scale.dart), [lib/logic/date_keys.dart](../lib/logic/date_keys.dart) and [lib/screens/mood_screen.dart](../lib/screens/mood_screen.dart).
- Commits: `876ffad` (date keys and validation) and `a4a5b4d` (scale widget).
- Tests: `test/logic/date_keys_test.dart` covers late night, year boundary, leap year and DST. `test/widgets/widgets_test.dart` checks semantics labels and the 48dp target. The integration test asserts "revising must not duplicate the day".
- Screenshots: `E03_mood_validation.png` and `E04_mood_check_in.png`.

---

## MS-3 · Meaningful analytics from emotional data

**Problem.** Averages over two or three data points look authoritative but are noise. Missing days must not be guessed. Numbers must not read as a diagnosis.

**Acceptance criteria**
- No average or direction is shown with fewer than 5 check-ins in a window. The app says how many more are needed.
- Missing days are counted and shown, never filled in.
- The trend view always carries a non-diagnostic statement.

| Option | Pros | Cons |
|---|---|---|
| A. Always show averages and a line chart | Looks impressive from day 1 | Misleading with small samples; interpolation invents data |
| **B. Minimum-sample gate + missing-day count + plain language (chosen)** | Honest; easy to explain | Less to show for new users |

**Decision.** Option B, with `kMinEntriesForTrend = 5`. The same threshold gates the AI prompt and the server stats function.

**Evidence**
- Code: [lib/logic/trends.dart](../lib/logic/trends.dart), [lib/widgets/trends_view.dart](../lib/widgets/trends_view.dart) and `computeStats` in [functions/stats.js](../functions/stats.js).
- Commits: `876ffad` and `a4a5b4d`.
- Tests: `trends_test.dart` checks that 4 entries are insufficient and exactly 5 are enough, and that missing days are counted. A widget test checks "insufficient data is explained, not averaged".
- Screenshot: `E11_trends.png`.

---

## MS-4 · Reminders that help without causing notification fatigue

**Problem.** Too many reminders, or reminders at night, push users to turn notifications off entirely.

**Acceptance criteria**
- No reminder during the user's quiet hours, including windows that wrap past midnight (for example 22:00–07:00).
- At most `dailyCap` reminders (1–3) per local day.
- No reminder after the user has already checked in that day.
- Every skipped reminder is logged with a human-readable reason that the user can see.
- A reminder time inside quiet hours is rejected when saving.

| Option | Pros | Cons |
|---|---|---|
| A. Fixed daily push to everyone (a topic broadcast) | Trivial | Ignores time zones, quiet hours and whether the user already checked in |
| **B. Per-user policy function on the device and the server, plus a suppression log (chosen)** | Explainable; testable as a pure function; same rules on the device and the server | Logic exists in two languages and has to be kept in sync |

**Decision.** Option B. `decideReminder()` exists in Dart ([lib/logic/reminder_policy.dart](../lib/logic/reminder_policy.dart)) and in JavaScript ([functions/reminderPolicy.js](../functions/reminderPolicy.js)), and each copy has its own tests. Local notifications skip quiet-hour slots, and today's reminders are cancelled after a check-in. The server function `sendDailyReminders` applies the same policy and writes `reminderLog`. The FCM topic `wellness_tips` is opt-in only.

**Evidence**
- Commits: `876ffad`, `9f48015` and `6c5b2a2`.
- Tests: `test/logic/reminder_policy_test.dart` (quiet hours wrapping and boundaries, cap, checked-in) and `functions/test/policy.test.js` (the same cases plus timezone fallback).
- Screenshot: `E13_reminder_suppressed_checked_in.png`.
- Backend output: [evidence/backend_checks.md](../evidence/backend_checks.md) shows `already_checked_in`, `quiet_hours`, and invalid input rejected.

---

## Additional decision · Journal conflict recovery

**Problem.** The spec asks for "autosave and conflict/error recovery". Two devices, or one device that goes offline and comes back, can each edit the same entry.

| Option | Pros | Cons |
|---|---|---|
| A. Last write wins | Simple | Silently loses one edit |
| **B. Version counter + transaction + user choice (chosen)** | Nothing is lost silently; the rules enforce `version == old + 1` on the server too | One extra dialog in a rare case |

**Evidence**
- Code: `save()` in [lib/services/journal_repository.dart](../lib/services/journal_repository.dart) and the editor dialog.
- Tests: rules test "journal update must advance version by exactly one" and the integration test.
- Screenshots: `E09_journal_conflict_dialog.png` and `E10_conflict_resolved_v3.png`.
