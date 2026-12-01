import 'package:flutter/material.dart';

import '../ai/reflective_prompt_engine.dart';

/// Shows the Featured AI Logic result: the prompt with its reason and
/// confidence, or the abstention (insufficient data / safety) with what to do.
class PromptCard extends StatelessWidget {
  const PromptCard({
    super.key,
    required this.result,
    this.onUse,
    this.onRate,
    this.onOpenResources,
    this.showBaseline = false,
  });

  final PromptResult result;
  final VoidCallback? onUse;
  final ValueChanged<bool>? onRate;
  final VoidCallback? onOpenResources;
  final bool showBaseline;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final r = result;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(children: [
              Icon(r.abstained ? Icons.pause_circle_outline : Icons.auto_awesome, color: scheme.primary),
              const SizedBox(width: 8),
              Expanded(child: Text(r.abstained ? 'No prompt today' : 'Reflection prompt', style: t.titleMedium)),
              if (!r.abstained) Chip(label: Text('${r.confidence!.name} confidence'), visualDensity: VisualDensity.compact),
            ]),
            const SizedBox(height: 8),
            if (r.abstained && r.abstainReason == 'safety') ...[
              Text(r.rationale!, key: const Key('safety-abstain')),
              const SizedBox(height: 8),
              FilledButton.icon(
                onPressed: onOpenResources,
                icon: const Icon(Icons.support_agent),
                label: const Text('Open support resources'),
              ),
            ] else if (r.abstained) ...[
              Text(r.rationale!, key: const Key('insufficient-abstain')),
            ] else ...[
              Text(r.prompt!, style: t.bodyLarge, key: const Key('prompt-text')),
              const SizedBox(height: 8),
              Text('Why: ${r.rationale}', style: t.bodySmall),
              const SizedBox(height: 8),
              Wrap(spacing: 8, children: [
                if (onUse != null) FilledButton.tonal(onPressed: onUse, child: const Text('Write about this')),
                if (onRate != null) ...[
                  IconButton(tooltip: 'Helpful', onPressed: () => onRate!(true), icon: const Icon(Icons.thumb_up_outlined)),
                  IconButton(tooltip: 'Not helpful', onPressed: () => onRate!(false), icon: const Icon(Icons.thumb_down_outlined)),
                ],
              ]),
            ],
            const Divider(),
            Text(kNonDiagnosticDisclosure, style: t.bodySmall?.copyWith(color: scheme.onSurfaceVariant)),
          ],
        ),
      ),
    );
  }
}
