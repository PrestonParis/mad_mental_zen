# Presenter Study Guide

Use this to prepare for the live "explain or modify this" questions. The grader may ask you to trace, change or defend any part of the code.

## 1. Files to know cold
| If asked about… | Open | Key lines to explain |
|---|---|---|
| Privacy / who can read what | `firestore.rules` | `isOwner(uid)`; the `moods` validation block; journal `version == resource.data.version + 1`; `role == resource.data.role` |
| One mood per day | `lib/logic/date_keys.dart`, `MoodRepository.save` | The document id *is* the local date key, so `set()` overwrites |
| AI prompt | `lib/ai/reflective_prompt_engine.dart` → `generate()` | Order: safety → insufficient data → themes. `MoodSignal` has no text field. |
| AI numbers | `lib/ai/evaluation.dart`, `test/ai/fixtures.json` | What "relevance accuracy" counts; why the baseline only gets credit on `steady` |
| Conflict | `JournalRepository.save` | Transaction reads the server version and throws `JournalConflict` if it differs |
| Reminders | `lib/logic/reminder_policy.dart` → `decideReminder` | Order of checks; quiet hours that wrap midnight (`h >= start || h < end`) |
| Cloud Functions | `functions/index.js` | `claimEvent` (idempotency), `recursiveDelete`, `sendDailyReminders` |
| Remote Config | `lib/services/remote_config_service.dart` | defaults → fetchAndActivate → `onConfigUpdated` → `notifyListeners` |

## 2. Practice live changes (try each once before recording)
1. **Make trends need 7 check-ins.** Change `kMinEntriesForTrend` in `lib/logic/constants.dart` to 7. Run `flutter test`: the "exactly 5 entries" tests fail, which shows the tests guard the rule. Change it back.
2. **Fix failure S28.** Change `tagRate('lonely') >= 0.3` to `>= 0.25` and run `dart run tool/evaluate_ai.dart`. S28 should now pass; check whether anything else broke.
3. **Allow a 1–10 scale.** Name the 3 places that would need to change: `MoodEntry.validate`, `firestore.rules` (score <= 5), and `MoodScale`.
4. **Raise the reminder cap to 4.** Change `ReminderSettings.maxCap`, the `SegmentedButton`, and the rules if needed, and explain why the cap exists.
5. **Show that Bob can't read Alice's data.** Run `npm --prefix functions run test:rules` under the emulators and point at the test.

## 3. Likely questions and short answers
- **Why is this "AI" if it's rules?** The course allows rules ("It may use rules, ML Kit…"). What makes it count is the contract, a baseline, a fixed evaluation set, a metric, failure cases and a fallback. Rules are explainable and keep private data on the device.
- **What happens if `onMoodWritten` fires twice?** `claimEvent` uses `create()` on `processedEvents/{eventId}`. The second attempt fails with ALREADY_EXISTS and returns early. The stats are also recomputed from source, so a replay produces the same numbers anyway.
- **Why are Functions and Storage on the emulator?** Both need the Blaze (paid) plan. The code deploys unchanged with `firebase deploy`. The production APK hides photos and uses client-side fallbacks.
- **What if the user is offline?** Firestore's offline persistence queues the write and the UI updates from the local cache. The mood save doesn't wait for the server. A journal transaction needs the network, so the editor shows "Offline… will retry".
- **What does the grader see in Analytics?** DebugView shows events live (after `adb shell setprop debug.firebase.analytics.app edu.gsu.pparis.mental_zen`). Funnels and standard reports can take up to 24h.
- **A limitation you would fix next?** S27–S30: the thresholds are hand-picked, and two failures sit right at the cut-offs.
