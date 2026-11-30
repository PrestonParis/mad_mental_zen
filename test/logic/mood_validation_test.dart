import 'package:flutter_test/flutter_test.dart';
import 'package:mental_zen/models/mood_entry.dart';

void main() {
  test('valid entry', () => expect(MoodEntry.validate(score: 3, tags: ['sleep'], note: 'ok'), isNull));
  test('missing score', () => expect(MoodEntry.validate(score: null, tags: [], note: ''), isNotNull));
  test('score boundaries', () {
    expect(MoodEntry.validate(score: 0, tags: [], note: ''), isNotNull);
    expect(MoodEntry.validate(score: 1, tags: [], note: ''), isNull);
    expect(MoodEntry.validate(score: 5, tags: [], note: ''), isNull);
    expect(MoodEntry.validate(score: 6, tags: [], note: ''), isNotNull);
  });
  test('unknown tag rejected', () => expect(MoodEntry.validate(score: 3, tags: ['xyz'], note: ''), isNotNull));
  test('too many tags rejected', () {
    expect(MoodEntry.validate(score: 3, tags: kMoodTags.take(6).toList(), note: ''), isNotNull);
  });
  test('note length boundary', () {
    expect(MoodEntry.validate(score: 3, tags: [], note: 'a' * 280), isNull);
    expect(MoodEntry.validate(score: 3, tags: [], note: 'a' * 281), isNotNull);
  });
}
