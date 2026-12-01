# Architecture

## Layers

```
┌──────────────────────────── Flutter app (lib/) ─────────────────────────────┐
│ screens/   SignIn · Home · Mood · Journal list/editor · Trends · Resources ·│
│            Settings            (go_router + bottom-nav StatefulShellRoute) │
│ widgets/   MoodScale · PromptCard · TrendsView     (pure, widget-tested)    │
│ ai/        ReflectivePromptEngine · evaluation      (pure Dart, on-device)  │
│ logic/     date_keys · trends · reminder_policy     (pure Dart, unit-tested)│
│ services/  AuthService · Mood/Journal/Resources/Profile repositories ·      │
│            NotificationService · RemoteConfigService · AnalyticsService     │
└───────────────┬──────────────────────────────────────────────┬─────────────┘
                │ Firebase SDKs                                │
   ┌────────────▼──────────── Firebase ───────────────────────▼────────────┐
   │ Auth (email+password, Google)   Firestore (+ offline cache, rules)     │
   │ Storage (journal photos)        Cloud Functions (Node 22, 2nd gen)     │
   │ Cloud Messaging                 Remote Config (real-time)              │
   │ Analytics                       Crashlytics                            │
   └────────────────────────────────────────────────────────────────────────┘
```

State management uses **Provider**. `AuthService` and `RemoteConfigService` are `ChangeNotifier`s. Screens read data through `StreamBuilder`s over Firestore snapshot streams, so updates appear without manual refreshes. `GoRouter.refreshListenable = AuthService` drives the signed-in/signed-out redirect.

## Where each service runs

The project is on the free **Spark** plan.

| Service | Real project | Local emulator | Notes |
|---|---|---|---|
| Auth | ✅ | ✅ | Email/password and Google |
| Firestore | ✅ (rules + indexes deployed) | ✅ | |
| Storage | – | ✅ | New buckets require Blaze. The photo button is hidden when Storage is not connected. |
| Cloud Functions | – | ✅ | Requires Blaze to deploy. The app falls back to client-side deletion and client-side streaks. |
| FCM, Remote Config, Analytics, Crashlytics | ✅ | (no emulator) | Always the real project, even in the emulator build |

Build with `--dart-define=USE_EMULATORS=true` for the full stack. A default build uses the real project.

## Data model (Firestore)

```
resources/{id}                       public; read: signed in; write: admin
deletionRequests/{uid}               {status: pending|done, requestedAt}
processedEvents/{eventId}            server only (idempotency)
users/{uid}                          {role: user|admin, displayName, timezone,
                                      reminders: {enabled, hour, minute,
                                      quietStartHour, quietEndHour, dailyCap, tips},
                                      fcmToken, createdAt}
  ├─ moods/{yyyy-MM-dd}              {dateKey, score 1..5, tags[≤5], note ≤280,
  │                                   timezone, updatedAt}
  ├─ journal/{autoId}                {title ≤120, body ≤20000, version, createdAt,
  │                                   updatedAt, imagePath?}
  ├─ savedResources/{resourceId}     {resourceId, savedAt}
  ├─ aiPrompts/{autoId}              {inputs: {scores, tags, count}, theme, prompt,
  │                                   rationale, confidence, abstained, feedback?}
  ├─ reminderLog/{autoId}            {dateKey, delivered, reason, source, delivery?, at}
  └─ stats/summary                   server-written: {totalEntries, currentStreak,
                                      last7Count, last7Average, updatedAt}
```

Composite indexes are in [firestore.indexes.json](../firestore.indexes.json): `reminderLog(dateKey, delivered)` for the daily-cap count query, and `resources(category, title)`.

## Cloud Functions ([functions/index.js](../functions/index.js))

| Function | Trigger | What it does | Idempotency |
|---|---|---|---|
| `onMoodWritten` | Firestore `users/{uid}/moods/{dateKey}` written | Recomputes `stats/summary`; sends an FCM push when the streak *reaches* 3, 7, 14 or 30 | Claims `processedEvents/{event.id}` with `create()`, so a duplicate delivery is skipped. The stats are recomputed from source, so even a replay gives the same result. |
| `onDeletionRequested` | Firestore `deletionRequests/{uid}` created | `recursiveDelete(users/{uid})`, deletes `users/{uid}/` from Storage, marks the request done | Same event claim; deleting twice is harmless |
| `sendDailyReminders` | HTTPS (a scheduled job on Blaze) | Applies `decideReminder` per user in their timezone; sends FCM; logs every decision | Daily cap is counted from `reminderLog` |

## Key user flow: mood check-in (UG-03 trace)

1. **Widget.** `MoodScale` `onChanged` sets `_score`, and the Save button calls `_MoodScreenState._save()` ([lib/screens/mood_screen.dart](../lib/screens/mood_screen.dart)).
2. **Validation.** `MoodEntry.validate` checks the score, tags and note length. An error shows inline (`mood-error`).
3. **Repository.** `MoodRepository.save` does `set()` on `users/{uid}/moods/{dateKey}`. With offline persistence the write lands in the local cache immediately and syncs later.
4. **Security rules.** These check the owner, the score range, that the key matches the document id, and the allowed fields.
5. **Cloud Function.** `onMoodWritten` updates `stats/summary`.
6. **Back to the UI.** `HomeScreen`'s `StreamBuilder` on `moods.watch()` emits the new list. The today card and the AI prompt rebuild, and `TrendsScreen` shows the server streak.
7. **Side effects.** Analytics logs `mood_logged`, and today's remaining reminders are cancelled (`already_checked_in`).

Loading shows a spinner. An error shows "Could not load… check your connection". An empty list shows the welcome text.

## Deep links
Local notifications carry `payload: '/mood'`, and FCM messages carry `data.route`. `NotificationService.routeRequests` is a stream that `MentalZenApp` listens to before calling `router.go(route)`. Foreground pushes show a `SnackBar` with an **Open** action.
