import 'package:flutter/material.dart';

import '../logic/trends.dart';
import '../models/mood_entry.dart';
import 'mood_scale.dart';

/// Trend summary for one window. Shows numbers only when there is enough
/// data; otherwise explains how many more check-ins are needed.
class TrendsView extends StatelessWidget {
  const TrendsView({super.key, required this.entries, required this.todayKey, this.serverStreak});

  final List<MoodEntry> entries;
  final String todayKey;
  final int? serverStreak;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    if (entries.isEmpty) {
      return const _Empty();
    }
    final week = summarize(entries, todayKey: todayKey, windowDays: 7);
    final month = summarize(entries, todayKey: todayKey, windowDays: 30);
    final streak = serverStreak ?? currentStreak(entries, todayKey: todayKey);
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        _StatTile(label: 'Current streak', value: '$streak day${streak == 1 ? '' : 's'}'),
        _SummaryCard(title: 'Last 7 days', s: week),
        _SummaryCard(title: 'Last 30 days', s: month),
        const SizedBox(height: 8),
        Text('Recent check-ins', style: t.titleMedium),
        const SizedBox(height: 8),
        _Bars(entries: entries.take(14).toList().reversed.toList()),
        const SizedBox(height: 16),
        Text(
          'These numbers summarize what you logged. They are not a measure of your mental health and are not a diagnosis. '
          'Days without a check-in are left out, not guessed.',
          style: t.bodySmall,
        ),
      ],
    );
  }
}

class _Empty extends StatelessWidget {
  const _Empty();
  @override
  Widget build(BuildContext context) => const Center(
        key: Key('trends-empty'),
        child: Padding(
          padding: EdgeInsets.all(32),
          child: Text('No check-ins yet. Log your mood to start seeing trends.', textAlign: TextAlign.center),
        ),
      );
}

class _StatTile extends StatelessWidget {
  const _StatTile({required this.label, required this.value});
  final String label;
  final String value;
  @override
  Widget build(BuildContext context) => Card(
        child: ListTile(title: Text(label), trailing: Text(value, style: Theme.of(context).textTheme.titleLarge)),
      );
}

class _SummaryCard extends StatelessWidget {
  const _SummaryCard({required this.title, required this.s});
  final String title;
  final TrendSummary s;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final arrow = switch (s.direction) { 'up' => '↑ rising', 'down' => '↓ dipping', 'steady' => '→ steady', _ => '' };
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(title, style: t.titleMedium),
          const SizedBox(height: 6),
          if (s.sufficient) ...[
            Text('Average ${s.average!.toStringAsFixed(1)} / 5  $arrow', style: t.headlineSmall),
            Text('${s.entryCount} check-ins, ${s.missingDays} day(s) missing', style: t.bodySmall),
          ] else
            Text(
              'Not enough data yet: ${s.entryCount} of $kMinEntriesForTrend check-ins needed in this window.',
              key: Key('insufficient-${s.windowDays}'),
            ),
        ]),
      ),
    );
  }
}

class _Bars extends StatelessWidget {
  const _Bars({required this.entries});
  final List<MoodEntry> entries;
  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return SizedBox(
      height: 120,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          for (final e in entries)
            Expanded(
              child: Semantics(
                label: '${e.dateKey}: ${MoodScale.labels[e.score - 1]}',
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 2),
                  child: Column(mainAxisAlignment: MainAxisAlignment.end, children: [
                    Container(height: 18.0 * e.score, decoration: BoxDecoration(color: scheme.primary, borderRadius: BorderRadius.circular(4))),
                    const SizedBox(height: 4),
                    Text(e.dateKey.substring(8), style: const TextStyle(fontSize: 10)),
                  ]),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
