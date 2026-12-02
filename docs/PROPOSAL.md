# Project Proposal: Mental Zen

> **Submitted late.** The proposal deadline was Nov 22, 2026. This proposal was written on Nov 30, 2026, when the project started.

## 1. Team information
| | |
|---|---|
| Team member | Preston Paris (solo), undergraduate track |
| Topic | **Mental Zen: Mental Wellness Journal** |
| GitHub repository | _https://github.com/PrestonParis/mad_mental_zen_ |
| Signed statement | See §7 |

**Summary.** Mental Zen is a private Flutter and Firebase app where a student logs a daily mood in two taps, keeps a private journal, sees honest trends, finds sourced support resources, and gets gentle reminders that respect quiet hours. A rule-based reflective-prompt feature suggests something to write about from mood scores and tags only. It abstains when data is thin or a safety signal appears.

## 2. Wireframes and screens (9)
1. **Sign in / Create account / Forgot password**: email, password, Google button, privacy note.
2. **Today (Home)**: today's mood card, Reflection prompt card (reason, confidence, 👍/👎, "Write about this"), baseline comparison switch.
3. **Mood check-in**: 5-face scale, tag chips, optional note, Save/Update, Delete.
4. **Journal list**: entries newest-first, swipe to delete, New entry button, empty state.
5. **Journal editor**: title, body, autosave status, photo button with progress bar, conflict dialog.
6. **Trends**: streak, 7-day and 30-day cards (or an "insufficient data" message), 14-day bars, non-diagnostic note.
7. **Resources**: crisis banner, category chips, Saved filter, sourced cards with a save toggle.
8. **Settings**: reminder time, quiet hours, cap of 1–3, test reminder, tips topic, reminder log, account, delete data, build info, test crash.
9. **Loading / redirect** (system).

**Navigation.** Signed out → Sign in. Signed in → a bottom bar with Today, Journal, Trends, Resources and Settings. Mood and the Journal editor are pushed routes. A tapped notification deep-links to `/mood` or `/trends`.

**Wireframe images:** the final screens in `evidence/` (E02–E15) replace the hand sketches.

**Use cases**
- (a) After class, a student logs "Okay + stress + school" in 5 seconds.
- (b) After a week, a prompt suggests reflecting on stress, and the student writes about it.
- (c) The student edits an entry on a laptop emulator and a phone at the same time and is asked which version to keep.
- (d) The student wants no buzzing after 10 PM, so quiet hours suppress reminders and the log says why.
- (e) The student wants to leave and deletes all their data.

## 3. Technical plan
- **Stack.** Flutter (one codebase, Material 3 accessibility, a course requirement) and Firebase (managed auth and real-time data, with no server to run).
- **Firebase services.** Auth, Firestore, Storage, FCM, Cloud Functions (×3), Remote Config, Analytics, Crashlytics. Functions and Storage run on the Local Emulator Suite because the project is on the free Spark plan.
- **APIs.** No external API, which keeps private data inside Firebase.
- **AI tools.** Claude Code was used as a coding assistant (logged in `AI_Usage_Log.md`). The in-app AI is a local rule engine and calls no external model.
- **Firestore schema.** See [ARCHITECTURE.md](ARCHITECTURE.md#data-model-firestore).
- **Security.** Owner-only rules on `users/{uid}/**`, field validation, no self-promotion to admin, optimistic concurrency on the journal, private Storage, no secrets in the repo, and synthetic demo data only.

## 4. Featured AI Logic contract
| | |
|---|---|
| Inputs | The last ≤14 check-ins: date, score 1–5, and tags from a fixed list. **No journal text or notes.** |
| Output | A prompt with theme, reason and confidence, **or** an abstention (`insufficient_data` / `safety` / `disabled`) |
| Data source | The user's own `moods` collection, read on the device |
| Non-AI baseline | A fixed prompt: "What is on your mind today?" |
| Fixed test cases | 30 synthetic scenarios in `test/ai/fixtures.json`, labelled before running |
| Named metric | **Relevance accuracy**, plus abstention precision/recall and safety recall |
| Failure fallback | Too little data: explain how many more check-ins are needed. Safety signal: show crisis resources instead. Remote Config off: no prompt. |

## 5. Acceptance criteria and evidence plan
| Feature / challenge | Acceptance criteria | Evidence |
|---|---|---|
| Auth and privacy | Invalid credentials are rejected with a message; account B gets `permission-denied` on A's data; delete-all removes everything | rules tests, integration test, E01/E14/E15 |
| Mood entry | 2 taps; one document per local date; score 1–5 validated on the client **and** in the rules | unit, widget and rules tests, E03/E04 |
| Journal | Autosaves 2 s after typing stops; a stale save produces a conflict dialog; no silent overwrite | rules test, integration test, E08–E10 |
| Trends | No average below 5 check-ins; missing days counted | unit and widget tests, E11 |
| Resources | Crisis banner always visible; category filter; saved state persists | E12 |
| Reminders | None in quiet hours; ≤ cap per day; none after check-in; every suppression logged | Dart and JS tests, E13, backend_checks |
| AI | Beats the baseline on relevance accuracy; 100% safety recall; no diagnostic wording | `test/ai`, AI_EVALUATION.md |
| MS-1 to MS-4 | See [DECISIONS.md](DECISIONS.md) | |

## 6. Timeline (compressed: Nov 30 to Dec 13)
| Dates | Work | Milestone |
|---|---|---|
| Nov 30 | Proposal, Firebase project, rules, core logic and AI v1/v2, functions, app screens | Milestone 1 (late) |
| Dec 1–5 | Console setup (auth providers, Remote Config, Analytics), device testing, polish | |
| Dec 6–10 | Rehearse the demo, record the video, fix issues found while rehearsing | Milestone 2 checkpoint |
| Dec 11–13 | Final APK, deck, README, submission | Final (Dec 13) |

## 7. Signed statement
I, Preston Paris, confirm that I will understand, verify, and be able to explain all work submitted for this project. I will record AI assistance in `AI_Usage_Log.md` and will use only synthetic or permitted demo data.

Signature: ____________________  Date: ____________
