import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:mental_zen/logic/date_keys.dart';
import 'package:mental_zen/main.dart' as app;

/// End-to-end journey against the local Firebase emulators, saving labelled
/// screenshots to evidence/. Uses synthetic accounts and data only.
///
///   firebase emulators:start            (in another terminal)
///   flutter drive --dart-define=USE_EMULATORS=true \
///     --driver=test_driver/integration_test.dart \
///     --target=integration_test/app_flow_test.dart
void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  var shotsReady = false;

  Future<void> shot(WidgetTester tester, String name) async {
    if (!shotsReady) {
      await binding.convertFlutterSurfaceToImage();
      shotsReady = true;
    }
    await tester.pump(const Duration(milliseconds: 700));
    await binding.takeScreenshot(name);
  }

  Future<void> settle(WidgetTester tester, [int ms = 1500]) async {
    for (var i = 0; i < ms ~/ 100; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  Future<void> waitFor(WidgetTester tester, Finder f, {int seconds = 20}) async {
    for (var i = 0; i < seconds * 10; i++) {
      await tester.pump(const Duration(milliseconds: 100));
      if (f.evaluate().isNotEmpty) return;
    }
    throw TestFailure('Timed out waiting for $f');
  }

  Future<void> tapF(WidgetTester tester, Finder f) async {
    await tester.ensureVisible(f.first);
    await tester.pump(const Duration(milliseconds: 200));
    await tester.tap(f.first);
    await tester.pump(const Duration(milliseconds: 300));
  }

  Future<void> signUp(WidgetTester tester, String email) async {
    await waitFor(tester, find.byKey(const Key('email')));
    await tapF(tester, find.text('Create a new account'));
    await tester.enterText(find.byKey(const Key('email')), email);
    await tester.enterText(find.byKey(const Key('password')), 'demo-pass-123');
    await tapF(tester, find.byKey(const Key('submit')));
    await waitFor(tester, find.byKey(const Key('today-mood')));
  }

  Future<void> goTab(WidgetTester tester, String label) async {
    await tapF(tester, find.descendant(of: find.byType(NavigationBar), matching: find.text(label)));
    await settle(tester);
  }

  testWidgets('Mental Zen journey (MEN-U1 / MEN-U2 evidence)', (tester) async {
    await app.main();
    final stamp = DateTime.now().millisecondsSinceEpoch;
    final db = FirebaseFirestore.instance;

    // ---- E01 invalid sign-in is rejected ----
    await waitFor(tester, find.byKey(const Key('email')));
    await tester.enterText(find.byKey(const Key('email')), 'not-an-email');
    await tester.enterText(find.byKey(const Key('password')), '123');
    await tapF(tester, find.byKey(const Key('submit')));
    await waitFor(tester, find.byKey(const Key('auth-error')));
    await shot(tester, 'E01_invalid_sign_in_rejected');

    // ---- Alice signs up: empty state ----
    await signUp(tester, 'alice.$stamp@example.test');
    final alice = FirebaseAuth.instance.currentUser!.uid;
    await settle(tester);
    await shot(tester, 'E02_home_empty_state');

    // ---- Validation: saving without a mood ----
    await tapF(tester, find.byKey(const Key('today-mood')));
    await waitFor(tester, find.byKey(const Key('save-mood')));
    await tapF(tester, find.byKey(const Key('save-mood')));
    await waitFor(tester, find.byKey(const Key('mood-error')));
    await shot(tester, 'E03_mood_validation');

    // ---- Check-in ----
    await tapF(tester, find.byKey(const Key('mood-4')));
    await tapF(tester, find.widgetWithText(FilterChip, 'sleep'));
    await shot(tester, 'E04_mood_check_in');
    await tapF(tester, find.byKey(const Key('save-mood')));
    await waitFor(tester, find.textContaining('Today: Good'));
    // 1 entry -> AI abstains (insufficient data)
    await waitFor(tester, find.byKey(const Key('insufficient-abstain')));
    await shot(tester, 'E05_ai_abstains_insufficient_data');

    // ---- Revise same day: still one document ----
    await tapF(tester, find.byKey(const Key('today-mood')));
    await waitFor(tester, find.text('Update check-in'));
    await tapF(tester, find.byKey(const Key('mood-3')));
    await tapF(tester, find.byKey(const Key('save-mood')));
    await waitFor(tester, find.textContaining('Today: Okay'));
    final moodDocs = await db.collection('users/$alice/moods').get();
    expect(moodDocs.size, 1, reason: 'revising must not duplicate the day');

    // ---- Seed 6 earlier synthetic days with frequent sleep tags ----
    final today = DateTime.now();
    final seeded = [3, 4, 3, 3, 4, 3];
    for (var i = 0; i < seeded.length; i++) {
      final key = dateKeyFor(DateTime(today.year, today.month, today.day - (i + 1)));
      await db.doc('users/$alice/moods/$key').set({
        'dateKey': key,
        'score': seeded[i],
        'tags': i.isEven ? ['sleep'] : <String>[],
        'note': '',
        'timezone': 'America/New_York',
        'updatedAt': FieldValue.serverTimestamp(),
      });
    }
    await waitFor(tester, find.byKey(const Key('prompt-text')));
    await shot(tester, 'E06_ai_prompt_with_reason');
    await tapF(tester, find.byKey(const Key('baseline-toggle')));
    await settle(tester, 800);
    await shot(tester, 'E07_baseline_prompt_comparison');
    await tapF(tester, find.byKey(const Key('baseline-toggle')));
    await settle(tester, 800);

    // ---- Use prompt -> journal entry ----
    await tapF(tester, find.text('Write about this'));
    await waitFor(tester, find.byKey(const Key('journal-body')));
    await tester.enterText(find.byKey(const Key('journal-body')), 'Synthetic entry: slept late, will try a wind-down routine.');
    await tapF(tester, find.byKey(const Key('save-journal')));
    await waitFor(tester, find.textContaining('Saved (v1)'));
    await shot(tester, 'E08_journal_saved_v1');

    // ---- Conflict: "another device" saves version 2 first ----
    final entryId = (await db.collection('users/$alice/journal').get()).docs.single.id;
    await db.doc('users/$alice/journal/$entryId').update({
      'body': 'Edited on my tablet.',
      'version': 2,
      'updatedAt': FieldValue.serverTimestamp(),
    });
    await tester.enterText(find.byKey(const Key('journal-body')), 'Edited on my phone at the same time.');
    await waitFor(tester, find.byKey(const Key('conflict-dialog')), seconds: 15);
    await shot(tester, 'E09_journal_conflict_dialog');
    await tapF(tester, find.text('Keep mine'));
    await waitFor(tester, find.textContaining('Saved (v3)'));
    await shot(tester, 'E10_conflict_resolved_v3');
    final saved = await db.doc('users/$alice/journal/$entryId').get();
    expect(saved['version'], 3);
    expect(saved['body'], 'Edited on my phone at the same time.');
    await tester.pageBack();
    await settle(tester);

    // ---- Trends and server-computed streak ----
    await goTab(tester, 'Trends');
    await waitFor(tester, find.textContaining('Average'));
    await settle(tester, 2500); // let onMoodWritten update stats
    await shot(tester, 'E11_trends');
    final stats = await db.doc('users/$alice/stats/summary').get();
    expect(stats.exists, isTrue, reason: 'onMoodWritten Cloud Function should write stats');

    // ---- Resources ----
    await goTab(tester, 'Resources');
    await waitFor(tester, find.byKey(const Key('crisis-banner')));
    await shot(tester, 'E12_resources_crisis_disclosure');

    // ---- Reminder policy: user already checked in -> suppressed ----
    await goTab(tester, 'Settings');
    await tapF(tester, find.byKey(const Key('test-reminder')));
    await waitFor(tester, find.textContaining('Suppressed'));
    await shot(tester, 'E13_reminder_suppressed_checked_in');

    // ---- Sign out, sign up Bob ----
    await tapF(tester, find.text('Sign out'));
    await signUp(tester, 'bob.$stamp@example.test');
    final bob = FirebaseAuth.instance.currentUser!.uid;
    expect(bob, isNot(alice));

    // Bob tries to read Alice's journal and moods directly: denied by rules.
    Object? journalError;
    try {
      await db.doc('users/$alice/journal/$entryId').get(const GetOptions(source: Source.server));
    } catch (e) {
      journalError = e;
    }
    expect(journalError, isA<FirebaseException>().having((e) => e.code, 'code', 'permission-denied'));
    Object? listError;
    try {
      await db.collection('users/$alice/moods').get(const GetOptions(source: Source.server));
    } catch (e) {
      listError = e;
    }
    expect(listError, isA<FirebaseException>().having((e) => e.code, 'code', 'permission-denied'));
    await goTab(tester, 'Journal');
    await waitFor(tester, find.byKey(const Key('journal-empty')));
    await shot(tester, 'E14_second_account_sees_nothing');

    // ---- Bob deletes all data (server function) ----
    await db.doc('users/$bob/moods/${dateKeyFor(today)}').set({
      'dateKey': dateKeyFor(today), 'score': 2, 'tags': <String>[], 'note': '', 'timezone': 'UTC',
      'updatedAt': FieldValue.serverTimestamp(),
    });
    await goTab(tester, 'Settings');
    await tapF(tester, find.byKey(const Key('delete-all')));
    await tapF(tester, find.byKey(const Key('confirm-delete-all')));
    await waitFor(tester, find.byKey(const Key('email')), seconds: 30);
    await shot(tester, 'E15_deleted_and_signed_out');
  });
}
