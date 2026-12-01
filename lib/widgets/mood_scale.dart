import 'package:flutter/material.dart';

/// Accessible 1-5 mood scale: five large labelled buttons (not a slider), each
/// with a screen-reader label and a 56dp tap target. Colour is never the only
/// cue; every option has a face and a word.
class MoodScale extends StatelessWidget {
  const MoodScale({super.key, required this.value, required this.onChanged});

  final int? value;
  final ValueChanged<int> onChanged;

  static const labels = ['Very low', 'Low', 'Okay', 'Good', 'Very good'];
  static const faces = ['😞', '🙁', '😐', '🙂', '😄'];

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        for (var i = 1; i <= 5; i++)
          Expanded(
            child: Semantics(
              button: true,
              selected: value == i,
              label: 'Mood $i of 5, ${labels[i - 1]}',
              excludeSemantics: true,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 3),
                child: InkWell(
                  key: Key('mood-$i'),
                  borderRadius: BorderRadius.circular(16),
                  onTap: () => onChanged(i),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 180),
                    constraints: const BoxConstraints(minHeight: 84),
                    decoration: BoxDecoration(
                      color: value == i ? scheme.primaryContainer : scheme.surfaceContainerHighest,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: value == i ? scheme.primary : Colors.transparent, width: 2),
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(faces[i - 1], style: const TextStyle(fontSize: 30)),
                        const SizedBox(height: 4),
                        Text(labels[i - 1], textAlign: TextAlign.center, style: Theme.of(context).textTheme.labelSmall),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}
