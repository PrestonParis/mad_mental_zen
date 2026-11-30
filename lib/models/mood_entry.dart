import 'package:cloud_firestore/cloud_firestore.dart';

/// Tags a user can attach to a mood check-in. Kept as a fixed list so the
/// AI engine only ever sees a bounded, non-free-text vocabulary.
const List<String> kMoodTags = [
  'sleep',
  'school',
  'work',
  'social',
  'exercise',
  'family',
  'stress',
  'gratitude',
  'lonely',
  'hopeless',
];

/// One mood check-in per local calendar day. The Firestore document id is the
/// date key (yyyy-MM-dd), so saving again on the same day revises the entry
/// instead of creating a duplicate.
class MoodEntry {
  MoodEntry({
    required this.dateKey,
    required this.score,
    this.tags = const [],
    this.note = '',
    this.timezone = 'UTC',
    this.updatedAt,
  });

  final String dateKey;
  final int score; // 1 (very low) .. 5 (very good)
  final List<String> tags;
  final String note;
  final String timezone;
  final DateTime? updatedAt;

  static const int minScore = 1;
  static const int maxScore = 5;
  static const int maxNoteLength = 280;

  /// Returns null when valid, or a user-facing message describing the problem.
  static String? validate({required int? score, required List<String> tags, required String note}) {
    if (score == null) return 'Pick how you feel today.';
    if (score < minScore || score > maxScore) return 'Mood must be between 1 and 5.';
    if (tags.length > 5) return 'Choose at most 5 tags.';
    if (tags.any((t) => !kMoodTags.contains(t))) return 'Unknown tag.';
    if (note.length > maxNoteLength) return 'Note must be $maxNoteLength characters or fewer.';
    return null;
  }

  Map<String, dynamic> toFirestore() => {
        'dateKey': dateKey,
        'score': score,
        'tags': tags,
        'note': note,
        'timezone': timezone,
        'updatedAt': FieldValue.serverTimestamp(),
      };

  factory MoodEntry.fromFirestore(Map<String, dynamic> d) => MoodEntry(
        dateKey: d['dateKey'] as String,
        score: (d['score'] as num).toInt(),
        tags: List<String>.from(d['tags'] ?? const []),
        note: (d['note'] ?? '') as String,
        timezone: (d['timezone'] ?? 'UTC') as String,
        updatedAt: (d['updatedAt'] as Timestamp?)?.toDate(),
      );
}
