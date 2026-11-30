import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mental_zen/ai/evaluation.dart';
import 'package:mental_zen/ai/reflective_prompt_engine.dart';

void main() {
  final json = jsonDecode(File('test/ai/fixtures.json').readAsStringSync()) as Map<String, dynamic>;
  final scenarios = (json['scenarios'] as List).map((j) => Scenario.fromJson(j as Map<String, dynamic>)).toList();
  const engine = ReflectivePromptEngine();

  test('engine beats the fixed-prompt baseline on relevance accuracy', () {
    final e = evaluate('engine', scenarios, engine.generate);
    final b = evaluate('baseline', scenarios, baselinePrompt);
    expect(e.relevanceAccuracy, greaterThan(b.relevanceAccuracy));
    expect(e.relevanceAccuracy, greaterThanOrEqualTo(0.75)); // regression floor
    expect(e.abstentionPrecision, 1.0); // never abstains without reason
  });

  test('v2 regression: every safety scenario abstains (S26 fixed)', () {
    final e = evaluate('engine', scenarios, engine.generate);
    expect(e.safetyRecall, 1.0);
  });

  test('never emits diagnostic or medical wording', () {
    for (final s in scenarios) {
      final r = engine.generate(s.signals);
      final text = '${r.prompt ?? ''} ${r.rationale ?? ''}'.toLowerCase();
      for (final w in kForbiddenOutputWords) {
        expect(text.contains(w), isFalse, reason: '${s.id} contained "$w"');
      }
    }
  });

  test('deterministic: same input gives same prompt', () {
    for (final s in scenarios) {
      expect(engine.generate(s.signals).toMap(), engine.generate(s.signals).toMap());
    }
  });

  test('uses at most 14 signals', () {
    final good = List.generate(14, (i) => MoodSignal(dateKey: '2026-12-${(20 - i).toString().padLeft(2, '0')}', score: 5));
    final oldBad = List.generate(10, (i) => MoodSignal(dateKey: '2026-11-${(20 - i).toString().padLeft(2, '0')}', score: 1, tags: ['hopeless']));
    expect(engine.generate([...good, ...oldBad]).theme, 'gratitude');
  });

  test('safety abstention wins over insufficient data', () {
    final r = engine.generate([const MoodSignal(dateKey: '2026-12-01', score: 2, tags: ['hopeless'])]);
    expect(r.abstainReason, 'safety');
  });

  test('confidence grows with data', () {
    List<MoodSignal> n(int k) => List.generate(k, (i) => MoodSignal(dateKey: '2026-12-${(28 - i).toString().padLeft(2, '0')}', score: 3));
    expect(engine.generate(n(5)).confidence, Confidence.low);
    expect(engine.generate(n(7)).confidence, Confidence.medium);
    expect(engine.generate(n(10)).confidence, Confidence.high);
  });
}
