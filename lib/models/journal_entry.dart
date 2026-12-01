import 'package:cloud_firestore/cloud_firestore.dart';

class JournalEntry {
  JournalEntry({
    required this.id,
    required this.title,
    required this.body,
    required this.version,
    this.createdAt,
    this.updatedAt,
    this.imagePath,
  });

  final String id;
  final String title;
  final String body;

  /// Incremented on every save; security rules require version == old + 1,
  /// which is how conflicting edits from two devices are detected.
  final int version;
  final DateTime? createdAt;
  final DateTime? updatedAt;
  final String? imagePath;

  static const int maxTitle = 120;
  static const int maxBody = 20000;

  static String? validate(String title, String body) {
    if (title.trim().isEmpty && body.trim().isEmpty) return 'Write something before saving.';
    if (title.length > maxTitle) return 'Title must be $maxTitle characters or fewer.';
    if (body.length > maxBody) return 'Entry is too long.';
    return null;
  }

  factory JournalEntry.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data()!;
    return JournalEntry(
      id: doc.id,
      title: (d['title'] ?? '') as String,
      body: (d['body'] ?? '') as String,
      version: (d['version'] ?? 1) as int,
      createdAt: (d['createdAt'] as Timestamp?)?.toDate(),
      updatedAt: (d['updatedAt'] as Timestamp?)?.toDate(),
      imagePath: d['imagePath'] as String?,
    );
  }
}
