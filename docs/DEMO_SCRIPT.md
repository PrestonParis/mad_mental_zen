# Demo Script: Mental Zen (target 22 minutes)

**Video title:** `MentalZen_PrestonParis_Final Demo`. Upload as **Unlisted** on YouTube.
**Presenter:** Preston Paris (solo; owns every question).
**Required topic questions:** **MEN-U1** (core workflow) and **MEN-U2** (Featured AI Logic).
**Lifecycle questions owned:** **UG-03** (data-flow trace), **UG-05** (testing), **UG-09** (responsible AI use).

## Before recording (checklist)
- [ ] `firebase emulators:start` is running. The Emulator UI at http://127.0.0.1:4000 is open in a browser tab.
- [ ] Android emulator booted. Run `flutter run --dart-define=USE_EMULATORS=true`.
- [ ] Firebase console tabs open: Remote Config, Analytics → DebugView, Crashlytics, Messaging.
- [ ] Turn on Analytics debug mode with `adb shell setprop debug.firebase.analytics.app edu.gsu.pparis.mental_zen`.
- [ ] Terminal ready with `scripts/run_all_tests.sh`.
- [ ] Slides open on the question-assignment slide.
- [ ] Only synthetic accounts (`alice@example.test`, `bob@example.test`).

## Timeline

| Time | Section | What to show | Question |
|---|---|---|---|
| 0:00–1:30 | **Opening** | Team (solo), topic, undergraduate track, intended users, the problem, proposal commitments. Question-assignment slide: MEN-U1, MEN-U2, UG-03, UG-05, UG-09, all owned by Preston. | |
| 1:30–5:00 | **Requirements and design** | Planned screens next to the final screens. Navigation flow. Architecture diagram. Firestore data model. One design change: the slider became five face buttons (DECISIONS MS-2). | |
| 5:00–9:30 | **MEN-U1 live** | See the MEN-U1 script below | **MEN-U1** |
| 9:30–12:30 | **Firebase services tour** | Remote Config live toggle (`seasonal_theme` → `winter`, then `ai_prompts_enabled` → false). Analytics DebugView events. FCM: send a test message to topic `wellness_tips`, shown as an in-app banner and then a tapped deep link. Crashlytics: Settings → Send test crash, relaunch, open the console. Functions logs in the Emulator UI. | |
| 12:30–16:30 | **MEN-U2 live** | See the MEN-U2 script below | **MEN-U2** |
| 16:30–20:00 | **Code and testing** | UG-03 trace (ARCHITECTURE.md "Key user flow") through `mood_screen.dart`, `mood_repository.dart`, `firestore.rules` and `functions/index.js`, ending at the `StreamBuilder`. UG-05: run `scripts/run_all_tests.sh` and point at boundary tests (4 vs 5 entries, quiet hours at 22:00 and 07:00, score 0/6). | **UG-03**, **UG-05** |
| 20:00–21:30 | **Responsible AI** | Refer to the separately submitted AI-use disclosure: explain one suggestion accepted after verification and one rejected or changed. | **UG-09** |
| 21:30–23:00 | **Reflection** | Verified claims, limitations (free plan, synthetic evaluation, no E2E encryption), next step (tune S28/S30 thresholds, deploy on Blaze). | |

## MEN-U1 script (core workflow)
> *"Using synthetic data, trace private journal/mood creation and retrieval; verify another account cannot view it, and demonstrate empty data, deletion, conflict recovery, and reminder caps."*

1. **Empty data.** Sign up `alice@example.test`. Show the home "not checked in" state, the empty Journal and Trends' "No check-ins yet".
2. **Creation.** Log a mood (Okay + sleep). Show the document `users/{uid}/moods/<today>` in the Emulator UI → Firestore. Write a journal entry; status shows "Saved (v1)".
3. **Retrieval.** Kill and relaunch the app. The data is still there.
4. **Another account cannot view it.** Sign out and sign up `bob@example.test`; his Journal is empty. Then run the rules tests and point at *"another account cannot read, list, edit or delete Alice's data"*. Optional: show E14.
5. **Conflict recovery.** As Alice, open the entry. In the Emulator UI, edit the document's `body` and set `version` to 2. Type in the app: the conflict dialog appears. Choose **Keep mine**; status shows v3.
6. **Reminder caps.** Settings: quiet hours 22–07, cap 1. Try a reminder time of 23:00: rejected. Set 20:00, then tap **Test reminder now**: suppressed, "already checked in". Open the Reminder log. Show `evidence/backend_checks.md` (quiet_hours from the server function).
7. **Deletion.** Swipe-delete a journal entry. Then Settings → **Delete all my data**. In the Emulator UI, `users/{uid}` is gone and the Functions log shows `onDeletionRequested`.

## MEN-U2 script (Featured AI Logic)
> *"Generate a reflective prompt from permitted mood patterns and compare it with fixed wording; report usefulness, privacy redaction, abstention, and the non-diagnostic disclosure."*

1. **Abstention (insufficient data).** With one check-in the card says "Log at least 5 check-ins…" (E05).
2. Add 6 earlier days of synthetic check-ins in the Emulator UI, or use the seeded account: a sleep-themed prompt appears with **Why** and **confidence** (E06).
3. **Comparison with fixed wording.** Flip **Compare: fixed baseline prompt** (E07).
4. **Metric.** Slide with the results table: relevance accuracy 82.6% vs 13.0%, safety recall 100%. Run `dart run tool/evaluate_ai.dart` live.
5. **Failure case and iteration.** S26: v1 missed a hopeless tag from 4 days ago, and v2 widened the window. Show the commit and the regression test. Mention the remaining S27–S30 failures honestly.
6. **Safety abstention.** Add the `hopeless` tag to today's check-in. The prompt is replaced by **Open support resources**.
7. **Privacy redaction.** Show the `MoodSignal` class (no text field) and the `toSignals()` comment. In the Emulator UI an `aiPrompts` document stores only scores and tags. Show the rules test that rejects a `journalText` input.
8. **Usefulness.** Tap 👍 and show the `feedback` field plus the `ai_prompt_rated` event in DebugView. Usefulness with real users is not measured, so say so.
9. **Non-diagnostic disclosure.** Read the footer on the card and on Trends. Show the test that forbids diagnostic words.
10. **Live variation.** In Remote Config set `ai_prompts_enabled = false`: the card shows "turned off" (the fallback).

## Question-ID slide text
| ID | Presenter | Slide / time | Evidence |
|---|---|---|---|
| MEN-U1 | Preston | slides 6–8, ~5:00 | E01–E15, rules tests, Emulator UI |
| MEN-U2 | Preston | slides 9–11, ~12:30 | AI_EVALUATION.md, `test/ai`, E05–E07 |
| UG-03 | Preston | slide 12, ~16:30 | ARCHITECTURE.md trace |
| UG-05 | Preston | slide 13, ~18:00 | test run output |
| UG-09 | Preston | slide 14, ~20:00 | Separate AI-use disclosure submitted directly to the instructor |
