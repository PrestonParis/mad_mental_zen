import 'package:cloud_firestore/cloud_firestore.dart';

import '../ai/reflective_prompt_engine.dart';
import '../models/mood_entry.dart';

class MoodRepository {
  MoodRepository(this._db);
  final FirebaseFirestore _db;

  CollectionReference<Map<String, dynamic>> _col(String uid) => _db.collection('users/$uid/moods');

  /// Newest first. Firestore's offline cache means this also works offline.
  Stream<List<MoodEntry>> watch(String uid, {int limit = 60}) => _col(uid)
      .orderBy('dateKey', descending: true)
      .limit(limit)
      .snapshots()
      .map((s) => s.docs.map((d) => MoodEntry.fromFirestore(d.data())).toList());

  /// Creates or revises the entry for [entry.dateKey] (one per local day).
  Future<void> save(String uid, MoodEntry entry) => _col(uid).doc(entry.dateKey).set(entry.toFirestore());

  Future<void> delete(String uid, String dateKey) => _col(uid).doc(dateKey).delete();

  Stream<Map<String, dynamic>?> watchStats(String uid) =>
      _db.doc('users/$uid/stats/summary').snapshots().map((s) => s.data());

  /// Records a generated prompt. Only scores/tags are stored as inputs (the
  /// rules reject anything else), which keeps journal text out of AI records.
  Future<DocumentReference> recordPrompt(String uid, List<MoodSignal> signals, PromptResult r) =>
      _db.collection('users/$uid/aiPrompts').add({
        'inputs': {
          'scores': signals.map((s) => s.score).toList(),
          'tags': signals.expand((s) => s.tags).toSet().toList(),
          'count': signals.length,
        },
        ...r.toMap(),
        'createdAt': FieldValue.serverTimestamp(),
      });

  Future<void> ratePrompt(String uid, String promptId, bool helpful) =>
      _db.doc('users/$uid/aiPrompts/$promptId').update({'feedback': helpful ? 'helpful' : 'not_helpful'});
}

/// Converts stored entries to the AI engine's input type. The note field is
/// deliberately dropped here: MoodSignal has no place for free text.
List<MoodSignal> toSignals(List<MoodEntry> newestFirst) =>
    [for (final e in newestFirst) MoodSignal(dateKey: e.dateKey, score: e.score, tags: e.tags)];
