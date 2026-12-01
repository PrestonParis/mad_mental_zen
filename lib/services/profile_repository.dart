import 'package:cloud_firestore/cloud_firestore.dart';

import '../logic/reminder_policy.dart';

class ProfileRepository {
  ProfileRepository(this._db);
  final FirebaseFirestore _db;

  Stream<Map<String, dynamic>?> watch(String uid) => _db.doc('users/$uid').snapshots().map((s) => s.data());

  Future<void> saveRemindersRaw(String uid, Map<String, dynamic> m) => _db.doc('users/$uid').update({'reminders': m});

  Future<void> saveFcmToken(String uid, String token) => _db.doc('users/$uid').update({'fcmToken': token});

  Future<void> logReminder(String uid, {required String dateKey, required ReminderDecision d, required String source}) =>
      _db.collection('users/$uid/reminderLog').add({
        'dateKey': dateKey,
        'delivered': d.deliver,
        'reason': d.reason,
        'source': source,
        'at': FieldValue.serverTimestamp(),
      });

  Stream<List<Map<String, dynamic>>> watchReminderLog(String uid) => _db
      .collection('users/$uid/reminderLog')
      .orderBy('at', descending: true)
      .limit(20)
      .snapshots()
      .map((s) => s.docs.map((d) => d.data()).toList());

  Future<int> deliveredCount(String uid, String dateKey) async {
    final q = await _db
        .collection('users/$uid/reminderLog')
        .where('dateKey', isEqualTo: dateKey)
        .where('delivered', isEqualTo: true)
        .count()
        .get();
    return q.count ?? 0;
  }

  /// Deletes every document the user owns.
  ///
  /// 1. Ask the server (Cloud Function onDeletionRequested) and wait briefly.
  /// 2. If the function is not running (free plan without emulators), fall
  ///    back to deleting each subcollection from the client. Rules allow the
  ///    owner to delete their own documents.
  Future<String> deleteAllData(String uid) async {
    final req = _db.doc('deletionRequests/$uid');
    try {
      await req.set({'status': 'pending', 'requestedAt': FieldValue.serverTimestamp()});
      final done = await req
          .snapshots()
          .firstWhere((s) => s.data()?['status'] == 'done')
          .timeout(const Duration(seconds: 8));
      if (done.exists) return 'server';
    } catch (_) {/* fall through to client-side deletion */}

    for (final sub in ['moods', 'journal', 'savedResources', 'aiPrompts', 'reminderLog']) {
      final docs = await _db.collection('users/$uid/$sub').get();
      final batch = _db.batch();
      for (final d in docs.docs) {
        batch.delete(d.reference);
      }
      await batch.commit();
    }
    await _db.doc('users/$uid').delete();
    return 'client';
  }
}
