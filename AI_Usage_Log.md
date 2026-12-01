# AI Transparency Log

The course requires disclosure of all AI assistance. This log is the honest record.

## Summary
| | |
|---|---|
| Tool | **Claude Code** (Anthropic, model Claude Opus 5.5), running in VS Code with access to this repository and a terminal |
| Scope of use | **Substantial.** At Preston's request, Claude Code chose the topic (Preston asked for "the easiest one" for a solo, late project), planned the work, and generated most of the Dart, JavaScript, security rules, tests and documentation in this repository on 2026-11-30. |
| Human role | Preston set the requirements (assignment page, solo, free Firebase plan, undergraduate track), approved the plan, and owns verification, the console setup, the live demo and the explanations. See "Preston's verification" below, which Preston fills in himself. |
| Data shared with the AI | The course assignment page and this repository's code. **No real user data.** All test and demo data is synthetic. |
| In-app AI | The app's Featured AI Logic is a local rule engine. **It does not call any AI service at runtime.** |

## Session log: 2026-11-30 (Claude Code)

| # | Prompt / task | What was generated | Accepted / changed / rejected after verification | How it was verified |
|---|---|---|---|---|
| 1 | "Work on Project 2 (late); pick the easiest topic" | Topic analysis → Mental Zen (single-user, no real-time multi-user sync) | Accepted by Preston | Compared all 11 topics' required features |
| 2 | Free Firebase setup | New project `mad-mental-zen-2026` (Spark); Functions and Storage on emulators | **Changed:** FlutterFire's iOS step failed (missing `xcodeproj` gem), so the project is Android-only | `flutterfire configure` output |
| 3 | Core logic (date keys, trends, reminder policy, validation) | `lib/logic/*`, `lib/models/mood_entry.dart`, 31 unit tests | Accepted | `flutter test test/logic`: 31/31 |
| 4 | Featured AI Logic v1 | Rule engine, 30 fixtures, evaluation harness | **Changed (v1 → v2):** the evaluation showed scenario S26 (hopeless tag 4 days ago) producing a normal prompt. The safety window was widened from 3 to 7 check-ins. | Safety recall 75% → 100%; regression test added |
| 5 | Security rules | `firestore.rules`, `storage.rules`, 12 rules tests | **Changed:** the first draft used `inputs.hasOnly(...)` on a map, which is invalid; corrected to `inputs.keys().hasOnly(...)` | `firebase emulators:exec … test:rules`: 15/15 |
| 6 | Cloud Functions | `onMoodWritten`, `onDeletionRequested`, `sendDailyReminders` | Accepted | Integration test checks `stats/summary` exists; `evidence/backend_checks.md` |
| 7 | FCM token code | Initially used `getToken()` / `onTokenRefresh` | **Changed:** they are deprecated in firebase_messaging 17; replaced with `register()` + `onRegistered` | `flutter analyze` clean |
| 8 | Journal editor save-on-exit | Initially called a `setState`-based save from `dispose()` | **Rejected and rewritten:** that would call `setState` on a disposed widget; replaced with a direct repository call | Code review; analyzer |
| 9 | Settings: reminder save | First version overwrote the `reminders` map and **dropped the `tips` flag** | **Changed:** saves the `{...settings, tips}` map | Code review |
| 10 | Widget test for trends | Expected one "Average 4.0" text | **Test was wrong:** the 7- and 30-day cards both show it; expectation corrected | Failing test output inspected |
| 11 | Android build | Gradle failed: flutter_local_notifications 23 requires compileSdk 37 | **Changed:** compileSdk set to 37, desugaring enabled | `flutter build apk` succeeded |
| 12 | End-to-end test | `integration_test/app_flow_test.dart` with 15 screenshots | Accepted | Passed on Android emulator (API 37) against Firebase emulators |
| 13 | Docs | README, ARCHITECTURE, SECURITY, DECISIONS, AI_EVALUATION, PROPOSAL, DEMO_SCRIPT | Accepted; numbers copied from actual test output | Re-ran `tool/evaluate_ai.dart` and checked each number |

### Design alternatives the AI proposed and that were rejected
- **Language-model prompts** (sending mood data to an LLM API). Rejected because of privacy (mental-health data leaving the device), cost, and non-deterministic output that is hard to evaluate. A local rule engine was chosen instead.
- **Client-side end-to-end encryption of the journal.** Rejected for scope and key-recovery risk (DECISIONS MS-1).
- **A mood slider from 1 to 10.** Rejected for accessibility (DECISIONS MS-2).

## Preston's verification (fill in before submitting)
For each item, note the date, what you checked yourself, and what you learned.

| Date | What I verified or changed myself | Result / what I learned |
|---|---|---|
| | Read `firestore.rules` and explained every `match` block out loud | |
| | Traced a mood check-in from widget → Firestore → function → UI (ARCHITECTURE.md) | |
| | Changed one AI threshold (e.g. lonely 30% → 25%), re-ran `dart run tool/evaluate_ai.dart`, and recorded the effect on S28 | |
| | Enabled auth providers and Remote Config in the console; tested the production APK | |
| | Ran `scripts/run_all_tests.sh` myself | |
