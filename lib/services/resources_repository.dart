import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/resource_item.dart';

class ResourcesRepository {
  ResourcesRepository(this._db);
  final FirebaseFirestore _db;

  /// Emits the published resources, or the bundled defaults when the
  /// collection is empty or cannot be reached (so crisis info always shows).
  Stream<({List<ResourceItem> items, bool fromServer})> watch() async* {
    try {
      await for (final s in _db.collection('resources').orderBy('title').snapshots()) {
        if (s.docs.isEmpty) {
          yield (items: kDefaultResources, fromServer: false);
        } else {
          yield (items: s.docs.map((d) => ResourceItem.fromMap(d.id, d.data())).toList(), fromServer: true);
        }
      }
    } catch (_) {
      yield (items: kDefaultResources, fromServer: false);
    }
  }

  Stream<Set<String>> watchSaved(String uid) =>
      _db.collection('users/$uid/savedResources').snapshots().map((s) => s.docs.map((d) => d.id).toSet());

  Future<void> setSaved(String uid, String resourceId, bool saved) {
    final ref = _db.doc('users/$uid/savedResources/$resourceId');
    return saved ? ref.set({'resourceId': resourceId, 'savedAt': FieldValue.serverTimestamp()}) : ref.delete();
  }

  /// Admin only (enforced by security rules).
  Future<void> publishDefaults() async {
    final batch = _db.batch();
    for (final r in kDefaultResources) {
      batch.set(_db.doc('resources/${r.id}'), r.toMap());
    }
    await batch.commit();
  }
}
