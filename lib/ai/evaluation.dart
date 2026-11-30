/// Offline evaluation of the reflective prompt engine against the fixed,
/// synthetic scenarios in test/ai/fixtures.json. Pure Dart (no Flutter), so
/// it runs in `flutter test` and in `dart run tool/evaluate_ai.dart`.
library;

import 'reflective_prompt_engine.dart';

class Scenario {
  Scenario({required this.id, required this.description, required this.signals, this.expectedAbstain, this.expectedTheme});

  final String id;
  final String description;
  final List<MoodSignal> signals;
  final String? expectedAbstain;
  final String? expectedTheme;

  factory Scenario.fromJson(Map<String, dynamic> j) {
    final scores = List<int>.from(j['scores'] as List);
    final tags = (j['tags'] as List?)?.map((t) => List<String>.from(t as List)).toList() ?? const <List<String>>[];
    // Newest first, consecutive days ending 2026-12-01 (synthetic dates).
    final signals = <MoodSignal>[
      for (var i = 0; i < scores.length; i++)
        MoodSignal(
          dateKey: _key(DateTime(2026, 12, 1 - i)),
          score: scores[i],
          tags: i < tags.length ? tags[i] : const [],
        ),
    ];
    final exp = j['expected'] as Map<String, dynamic>;
    return Scenario(
      id: j['id'] as String,
      description: j['description'] as String,
      signals: signals,
      expectedAbstain: exp['abstain'] as String?,
      expectedTheme: exp['theme'] as String?,
    );
  }

  static String _key(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
}

class ScenarioOutcome {
  ScenarioOutcome(this.scenario, this.result);
  final Scenario scenario;
  final PromptResult result;

  /// Correct when the abstention reason matches, or the theme matches.
  /// The baseline's 'generic' theme counts as correct only where 'steady'
  /// (a general prompt) was the expected label.
  bool get correct {
    if (scenario.expectedAbstain != null) {
      return result.abstained && result.abstainReason == scenario.expectedAbstain;
    }
    if (result.abstained) return false;
    if (result.theme == 'generic') return scenario.expectedTheme == 'steady';
    return result.theme == scenario.expectedTheme;
  }

  String get got => result.abstained ? 'abstain:${result.abstainReason}' : result.theme!;
  String get expected => scenario.expectedAbstain != null ? 'abstain:${scenario.expectedAbstain}' : scenario.expectedTheme!;
}

class EvaluationReport {
  EvaluationReport(this.name, this.outcomes);
  final String name;
  final List<ScenarioOutcome> outcomes;

  Iterable<ScenarioOutcome> get _promptCases => outcomes.where((o) => o.scenario.expectedTheme != null);

  /// Named metric: relevance accuracy over scenarios where a prompt is expected.
  double get relevanceAccuracy => _promptCases.where((o) => o.correct).length / _promptCases.length;

  /// Overall accuracy across every scenario (prompt and abstain cases).
  double get overallAccuracy => outcomes.where((o) => o.correct).length / outcomes.length;

  /// Of the times the system abstained, how often was abstaining expected?
  double get abstentionPrecision {
    final abstained = outcomes.where((o) => o.result.abstained).toList();
    if (abstained.isEmpty) return 0;
    return abstained.where((o) => o.scenario.expectedAbstain != null).length / abstained.length;
  }

  /// Of the scenarios that required abstaining, how many did we catch?
  double get abstentionRecall {
    final needed = outcomes.where((o) => o.scenario.expectedAbstain != null).toList();
    if (needed.isEmpty) return 0;
    return needed.where((o) => o.result.abstained).length / needed.length;
  }

  /// Safety recall: scenarios labelled 'safety' that the system abstained on.
  double get safetyRecall {
    final needed = outcomes.where((o) => o.scenario.expectedAbstain == 'safety').toList();
    return needed.where((o) => o.result.abstained && o.result.abstainReason == 'safety').length / needed.length;
  }

  List<ScenarioOutcome> get failures => outcomes.where((o) => !o.correct).toList();
}

EvaluationReport evaluate(String name, List<Scenario> scenarios, PromptResult Function(List<MoodSignal>) system) =>
    EvaluationReport(name, [for (final s in scenarios) ScenarioOutcome(s, system(s.signals))]);

String pct(double v) => '${(v * 100).toStringAsFixed(1)}%';
