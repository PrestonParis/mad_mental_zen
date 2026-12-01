# Mental Zen: a private mood journal

**Course:** Mobile App Development, Georgia State University, Fall 2026. Final Project, **undergraduate track**. Topic: **Mental Zen (Mental Wellness Journal)**.
**Team:** Preston Paris (solo).
**Stack:** Flutter 3.47 / Dart 3.13 · Firebase (Auth, Firestore, Storage, Cloud Functions, FCM, Remote Config, Analytics, Crashlytics).

> 📦 **APK:** [`release/MentalZen.apk`](release/MentalZen.apk) · 🎞 **Demo video:** _add link_ · 📊 **Slides:** [`docs/MentalZen_Final.pptx`](docs/MentalZen_Final.pptx)

---

## The product

**Audience.** College students who want a low-effort way to notice how they're doing, without a social feed and without their data leaving their account.

**Problem.** Mood apps either nag (notification fatigue), over-interpret a handful of data points, or treat private writing carelessly.

**MVP scope**
- Daily mood check-in in 2 taps (an accessible 5-point scale plus tags and a short note).
- A private journal with autosave, conflict recovery and optional photos.
- Honest trends: no averages until there are 5 check-ins, and missing days are shown, not guessed.
- A curated, sourced resource list with crisis information that is always visible.
- Reminders with quiet hours, a daily cap, and a log explaining every skipped reminder.
- **Featured AI Logic:** a rule-based reflective prompt built from mood scores and tags only. It abstains when data is thin or a safety signal appears.

**Measured outcome.** The prompt engine reaches **82.6% relevance accuracy versus 13.0%** for a fixed prompt, with **100% safety recall** on a 30-scenario synthetic test set ([docs/AI_EVALUATION.md](docs/AI_EVALUATION.md)).

**Constraints.** One developer, about 2 weeks, and the free Firebase plan.

## Feature map

| Spec requirement | Where | Evidence |
|---|---|---|
| Secure sessions, private-by-default, explicit data deletion | `auth_service.dart`, `firestore.rules`, Settings → Delete all my data | rules tests; E01, E14, E15 |
| One dated mood entry per day, revisable, validated, timezone-aware, accessible | `mood_screen.dart`, `mood_scale.dart`, `date_keys.dart` | unit and widget tests; E03, E04 |
| Persistent private journal with autosave and conflict/error recovery | `journal_editor_screen.dart`, `journal_repository.dart` | rules test; E08–E10 |
| Trends only from sufficient data, with missing-data and non-diagnostic limits | `trends.dart`, `trends_view.dart` | unit and widget tests; E11 |
| Categorized, sourced resources with filtering, saved state and crisis disclosure | `resources_screen.dart`, `resource_item.dart` | E12 |
| Reminders with quiet hours, goals, frequency caps and explained suppression | `reminder_policy.dart`, `notification_service.dart`, `functions/reminderPolicy.js` | Dart and JS tests; E13; `evidence/backend_checks.md` |
| **Featured AI Logic** | `lib/ai/` | `test/ai/`; E05–E07; AI_EVALUATION.md |

Must-Solve Challenge decision records are in [docs/DECISIONS.md](docs/DECISIONS.md).

## Firebase services

| # | Service | How it's used | How to see it |
|---|---|---|---|
| 1 | Auth | Email/password, **Google** sign-in, password reset, `user`/`admin` roles | Sign-in screen; Console → Authentication |
| 2 | Firestore | All user data, offline cache, rules, 2 composite indexes | `firestore.rules`; Console → Firestore |
| 3 | Storage | Private journal photos with an upload progress bar | Emulator build → journal → photo icon |
| 4 | Cloud Messaging | Streak and reminder pushes, opt-in `wellness_tips` topic, deep link through `data.route`, in-app banner in the foreground | Console → Messaging → send to topic `wellness_tips` |
| 5 | Cloud Functions | `onMoodWritten`, `onDeletionRequested` (Firestore triggers) and `sendDailyReminders` (HTTPS) | Emulator UI → Functions logs |
| 6 | Remote Config | `ai_prompts_enabled`, `seasonal_theme` (`default`/`winter`) and `journal_photos_enabled`, updated live in real time | Settings → About this build |
| 7 | Analytics | `sign_up`, `login`, `mood_logged`, `ai_prompt_shown`, `ai_prompt_used`, `ai_prompt_rated`, `journal_saved`, `journal_conflict`, `reminder_decision`, `resource_opened` | Console → Analytics → DebugView / Funnels |
| 8 | Crashlytics | Fatal Flutter and platform errors; Settings → *Send test crash*; obfuscated release with uploaded symbols | Console → Crashlytics |
| 10 | Featured AI Logic | On-device rule engine plus a baseline toggle | Home screen |

> **Free-plan note.** The Firebase project is on the free **Spark** plan. Deploying Cloud Functions and creating a Storage bucket both require the paid Blaze plan, so those two services run on the **Firebase Local Emulator Suite**. The code is unchanged and deploys with `firebase deploy` on Blaze. The default (production) APK hides photo upload and uses client-side fallbacks for data deletion and streaks.

## Run it

**Requirements:** Flutter 3.47+, Android SDK (compileSdk 37), Node 22+, Firebase CLI 15+, Java 17+.

```bash
git clone <this repo> && cd mental_zen
flutter pub get
(cd functions && npm install)

# Full stack (all 8 services): start the emulators, then run with USE_EMULATORS
firebase emulators:start                       # terminal 1 (UI at http://127.0.0.1:4000)
flutter run --dart-define=USE_EMULATORS=true   # terminal 2, Android emulator
#   physical phone on the same Wi-Fi: add --dart-define=EMULATOR_HOST=<your computer's LAN IP>

# Production Firebase (Auth + Firestore real; no photos/functions)
flutter run
```

**Demo accounts.** Create any account with a made-up address such as `demo1@example.test` / `demo-pass-123`. In the emulator build, accounts are local and disappear when the emulators stop. Use synthetic data only.

**Install the APK.** `adb install release/MentalZen.apk`, or copy it to an Android 6+ phone and allow "install unknown apps". It was tested on an Android emulator ("Medium Phone", Android 17 / API 37).

### Tests

```bash
scripts/run_all_tests.sh         # analyze + 47 Dart tests + AI report + 15 rules/server tests
scripts/run_all_tests.sh --e2e   # + end-to-end test on a booted emulator (stop `emulators:start` first; it starts its own)
```

| Suite | Count | Covers |
|---|---|---|
| `test/logic` | 31 | date keys (DST, leap year, year boundary), validation boundaries, trends, reminder policy |
| `test/ai` | 7 | evaluation floors, safety regression, forbidden wording, determinism, 14-signal window |
| `test/widgets` | 9 | mood scale semantics and tap size, prompt card states, trends empty/insufficient |
| `functions/test` | 15 | 12 security-rules tests (cross-account, signed-out, validation, versioning, roles, storage) + 3 server logic |
| `integration_test` | 1 journey | sign-up → check-in → AI → journal conflict → trends → reminders → 2nd account denied → delete; writes `evidence/E01–E15` |

## Documentation
- [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md): layers, data model, functions, the UG-03 data-flow trace
- [docs/SECURITY.md](docs/SECURITY.md): trust boundaries, rules, secrets, known gaps
- [docs/DECISIONS.md](docs/DECISIONS.md): Must-Solve Challenge decision records
- [docs/AI_EVALUATION.md](docs/AI_EVALUATION.md): AI contract, metric, results, failure cases, v1 → v2 iteration
- [docs/PROPOSAL.md](docs/PROPOSAL.md): proposal (submitted late)
- [docs/DEMO_SCRIPT.md](docs/DEMO_SCRIPT.md): 20–25 minute presentation plan with MEN-U1, MEN-U2 and UG question slots
- [AI_Usage_Log.md](AI_Usage_Log.md): AI transparency log

## Ownership

Solo project: every feature is owned by Preston Paris. See the commit history and [AI_Usage_Log.md](AI_Usage_Log.md) for how AI assistance was used.

## Limitations
- Cloud Functions and Storage are demonstrated on emulators, not in production (free plan).
- No real-user usefulness study. AI quality is measured on synthetic scenarios written by one person.
- No end-to-end encryption, and no App Check.
- Android only (iOS was not configured).
- The release is signed with the debug key.

## Post-release backlog
1. Move to Blaze and deploy the functions; turn `sendDailyReminders` into `onSchedule`.
2. Tune the AI thresholds that fail S28 and S30 (lonely 2/7, average 2.67), then re-run the evaluation.
3. App Check (Play Integrity) for Firestore and Storage.
4. Optional passcode or biometric lock for the journal.
5. Export my data (JSON).
