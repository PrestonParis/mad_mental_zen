import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mental_zen/ai/reflective_prompt_engine.dart';
import 'package:mental_zen/models/mood_entry.dart';
import 'package:mental_zen/widgets/mood_scale.dart';
import 'package:mental_zen/widgets/prompt_card.dart';
import 'package:mental_zen/widgets/trends_view.dart';

Widget wrap(Widget w) => MaterialApp(home: Scaffold(body: w));

void main() {
  group('MoodScale', () {
    testWidgets('tapping a face reports its score', (tester) async {
      int? picked;
      await tester.pumpWidget(wrap(MoodScale(value: null, onChanged: (v) => picked = v)));
      await tester.tap(find.byKey(const Key('mood-4')));
      expect(picked, 4);
    });

    testWidgets('every option has a screen-reader label', (tester) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(wrap(MoodScale(value: 2, onChanged: (_) {})));
      for (var i = 1; i <= 5; i++) {
        expect(find.bySemanticsLabel(RegExp('Mood $i of 5')), findsOneWidget);
      }
      handle.dispose();
    });

    testWidgets('tap targets are at least 48dp tall', (tester) async {
      await tester.pumpWidget(wrap(MoodScale(value: null, onChanged: (_) {})));
      expect(tester.getSize(find.byKey(const Key('mood-1'))).height, greaterThanOrEqualTo(48));
    });
  });

  group('PromptCard', () {
    testWidgets('safety abstention shows resources button, no prompt', (tester) async {
      var opened = false;
      await tester.pumpWidget(wrap(SingleChildScrollView(
        child: PromptCard(
          result: PromptResult.abstain('safety', 'Here are support resources.'),
          onOpenResources: () => opened = true,
        ),
      )));
      expect(find.byKey(const Key('safety-abstain')), findsOneWidget);
      expect(find.byKey(const Key('prompt-text')), findsNothing);
      await tester.tap(find.text('Open support resources'));
      expect(opened, isTrue);
    });

    testWidgets('always shows the non-diagnostic disclosure', (tester) async {
      await tester.pumpWidget(wrap(SingleChildScrollView(
        child: PromptCard(result: PromptResult.abstain('insufficient_data', 'Log 5 check-ins.')),
      )));
      expect(find.textContaining('not medical advice'), findsOneWidget);
      expect(find.byKey(const Key('insufficient-abstain')), findsOneWidget);
    });

    testWidgets('prompt shows its reason and confidence', (tester) async {
      await tester.pumpWidget(wrap(SingleChildScrollView(
        child: PromptCard(
          result: PromptResult.prompt(theme: 'sleep', prompt: 'P?', rationale: 'R.', confidence: Confidence.medium),
          onUse: () {},
        ),
      )));
      expect(find.text('P?'), findsOneWidget);
      expect(find.text('Why: R.'), findsOneWidget);
      expect(find.text('medium confidence'), findsOneWidget);
    });
  });

  group('TrendsView', () {
    testWidgets('empty state', (tester) async {
      await tester.pumpWidget(wrap(const TrendsView(entries: [], todayKey: '2026-12-10')));
      expect(find.byKey(const Key('trends-empty')), findsOneWidget);
    });

    testWidgets('insufficient data is explained, not averaged', (tester) async {
      final e = [MoodEntry(dateKey: '2026-12-10', score: 4), MoodEntry(dateKey: '2026-12-09', score: 2)];
      await tester.pumpWidget(wrap(TrendsView(entries: e, todayKey: '2026-12-10')));
      expect(find.byKey(const Key('insufficient-7')), findsOneWidget);
      expect(find.textContaining('Average'), findsNothing);
    });

    testWidgets('shows average once there are 5 entries', (tester) async {
      final e = [for (var d = 10; d > 5; d--) MoodEntry(dateKey: '2026-12-${d.toString().padLeft(2, '0')}', score: 4)];
      await tester.pumpWidget(wrap(TrendsView(entries: e, todayKey: '2026-12-10')));
      expect(find.textContaining('Average 4.0'), findsNWidgets(2)); // 7- and 30-day windows
    });
  });
}
