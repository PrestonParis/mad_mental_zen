# Security and Privacy Notes

## Trust boundaries
| Boundary | Enforced by |
|---|---|
| Device → Firestore/Storage | Security rules ([firestore.rules](../firestore.rules), [storage.rules](../storage.rules)). The client is never trusted. |
| Server-only data (`stats`, `processedEvents`, deletion status) | Rules deny client writes. Cloud Functions use the Admin SDK. |
| Mood data → AI engine | The `MoodSignal` type has no text field. The engine runs on the device and makes no network calls. |
| App → Analytics | Event parameters are counts, booleans and themes only. They never include journal text, notes or mood scores. |

## Rules summary
- Every document under `users/{uid}` can be read or written only by `request.auth.uid == uid`.
- Field allow-lists (`hasOnly`) block unexpected fields.
- Types and ranges are validated: score is an int from 1 to 5, at most 5 tags, a note of at most 280 characters, a title of at most 120, and a body of at most 20,000.
- Journal optimistic concurrency: an update must set `version == resource.version + 1`.
- Roles: profiles are created with `role: 'user'` only, and the role can never change from the client. Only `admin` can write `resources`. To make an admin, set `role` in the Firebase console.
- Storage: owner-only, images only, under 5 MB.

These are covered by 12 automated rules tests: `firebase emulators:exec --only firestore,storage "npm --prefix functions run test:rules"`.

## Secrets
- No service-account keys, tokens or keystores are in the repository. `.gitignore` excludes `*.jks`, `*.keystore`, `key.properties` and `.env`.
- `android/app/google-services.json` and `lib/firebase_options.dart` are **client** configuration. They are meant to ship inside the app and are protected by the rules above, so they are not secrets.
- The release APK is signed with the default debug key. That is fine for a class demo, but a store release needs a private upload key.

## Network
- HTTPS everywhere. Cleartext is allowed **only** for the local emulator hosts (`10.0.2.2`, `localhost`, `127.0.0.1`) through `network_security_config.xml`.

## Data minimization and user control
- All demo data is synthetic (`alice.<n>@example.test` and similar).
- **Delete all my data** (Settings) removes every mood, journal entry, photo, saved resource, AI record and reminder log. It does this on the server through `onDeletionRequested`, or on the client when the functions are not running.
- Crisis information (988) is always visible on Resources. The app states that it is not a clinical service.

## Known gaps
- No App Check (an optional stretch goal).
- No end-to-end encryption. A project owner could read data in the console (see DECISIONS MS-1).
- Firestore's offline cache stores data unencrypted on the device. It relies on the device lock screen.
