import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';

import '../models/journal_entry.dart';

/// Thrown when the server copy changed since this device loaded it.
class JournalConflict implements Exception {
  JournalConflict(this.server);
  final JournalEntry server;
}

class JournalRepository {
  JournalRepository(this._db, this._storage);
  final FirebaseFirestore _db;
  final FirebaseStorage? _storage;

  CollectionReference<Map<String, dynamic>> _col(String uid) => _db.collection('users/$uid/journal');

  Stream<List<JournalEntry>> watch(String uid) => _col(uid)
      .orderBy('updatedAt', descending: true)
      .snapshots()
      .map((s) => s.docs.map(JournalEntry.fromDoc).toList());

  Future<JournalEntry?> get(String uid, String id) async {
    final d = await _col(uid).doc(id).get();
    return d.exists ? JournalEntry.fromDoc(d) : null;
  }

  Future<String> create(String uid, {required String title, required String body}) async {
    final ref = _col(uid).doc();
    await ref.set({
      'title': title,
      'body': body,
      'version': 1,
      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    });
    return ref.id;
  }

  /// Saves an edit made on top of [baseVersion]. If the server has moved on
  /// (another device saved first), throws [JournalConflict] with the server
  /// copy so the user can choose which version to keep. The security rules
  /// enforce the same version check, so a client bug cannot bypass it.
  Future<int> save(String uid, String id, {required int baseVersion, required String title, required String body, String? imagePath}) {
    final ref = _col(uid).doc(id);
    return _db.runTransaction((tx) async {
      final snap = await tx.get(ref);
      if (!snap.exists) throw StateError('Entry was deleted.');
      final server = JournalEntry.fromDoc(snap);
      if (server.version != baseVersion) throw JournalConflict(server);
      final next = baseVersion + 1;
      tx.update(ref, {
        'title': title,
        'body': body,
        'version': next,
        'updatedAt': FieldValue.serverTimestamp(),
        'imagePath': ?imagePath,
      });
      return next;
    });
  }

  Future<void> delete(String uid, JournalEntry e) async {
    await _col(uid).doc(e.id).delete();
    if (e.imagePath != null && _storage != null) {
      try {
        await _storage.ref(e.imagePath).delete();
      } catch (_) {/* already gone */}
    }
  }

  bool get photosAvailable => _storage != null;

  /// Uploads a photo and reports progress (0..1). Returns the storage path.
  Stream<double> uploadPhoto(String uid, String entryId, File file, void Function(String path) onDone) {
    final path = 'users/$uid/journal/${entryId}_${DateTime.now().millisecondsSinceEpoch}.jpg';
    final task = _storage!.ref(path).putFile(file, SettableMetadata(contentType: 'image/jpeg'));
    return task.snapshotEvents.map((s) {
      if (s.state == TaskState.success) onDone(path);
      if (s.state == TaskState.error) throw StateError('Upload failed');
      return s.totalBytes == 0 ? 0.0 : s.bytesTransferred / s.totalBytes;
    });
  }

  Future<String> photoUrl(String path) => _storage!.ref(path).getDownloadURL();
}
