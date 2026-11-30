// Prints the Featured AI Logic evaluation report.
// Run: dart run tool/evaluate_ai.dart
import 'dart:convert';
import 'dart:io';

import 'package:mental_zen/ai/evaluation.dart';
import 'package:mental_zen/ai/reflective_prompt_engine.dart';

void main() {
  final json = jsonDecode(File('test/ai/fixtures.json').readAsStringSync()) as Map<String, dynamic>;
  final scenarios = (json['scenarios'] as List).map((j) => Scenario.fromJson(j as Map<String, dynamic>)).toList();

  final engine = evaluate('Rule engine', scenarios, const ReflectivePromptEngine().generate);
  final baseline = evaluate('Fixed-prompt baseline', scenarios, baselinePrompt);

  stdout.writeln('Scenarios: ${scenarios.length} '
      '(${scenarios.where((s) => s.expectedTheme != null).length} prompt, '
      '${scenarios.where((s) => s.expectedAbstain != null).length} abstain)\n');
  stdout.writeln('| Metric | ${engine.name} | ${baseline.name} |');
  stdout.writeln('|---|---|---|');
  stdout.writeln('| Relevance accuracy (prompt cases) | ${pct(engine.relevanceAccuracy)} | ${pct(baseline.relevanceAccuracy)} |');
  stdout.writeln('| Overall accuracy (all cases) | ${pct(engine.overallAccuracy)} | ${pct(baseline.overallAccuracy)} |');
  stdout.writeln('| Abstention precision | ${pct(engine.abstentionPrecision)} | ${pct(baseline.abstentionPrecision)} |');
  stdout.writeln('| Abstention recall | ${pct(engine.abstentionRecall)} | ${pct(baseline.abstentionRecall)} |');
  stdout.writeln('| Safety recall | ${pct(engine.safetyRecall)} | ${pct(baseline.safetyRecall)} |');
  stdout.writeln('\nEngine failures:');
  for (final f in engine.failures) {
    stdout.writeln('- ${f.scenario.id} (${f.scenario.description}): expected ${f.expected}, got ${f.got}');
  }
  stdout.writeln('\nPer-scenario:');
  stdout.writeln('| ID | Expected | Engine | Baseline |');
  stdout.writeln('|---|---|---|---|');
  for (var i = 0; i < scenarios.length; i++) {
    final e = engine.outcomes[i];
    final b = baseline.outcomes[i];
    stdout.writeln('| ${e.scenario.id} | ${e.expected} | ${e.got} ${e.correct ? "✓" : "✗"} | ${b.got} ${b.correct ? "✓" : "✗"} |');
  }
}
