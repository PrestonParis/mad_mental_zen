import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../ai/reflective_prompt_engine.dart';
import '../logic/date_keys.dart';
import '../models/mood_entry.dart';
import '../services/app_services.dart';
import '../services/auth_service.dart';
import '../services/mood_repository.dart';
import '../services/remote_config_service.dart';
import '../widgets/mood_scale.dart';
import '../widgets/prompt_card.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});
  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  static const _engine = ReflectivePromptEngine();
  String? _lastRecordedKey; // avoid recording the same prompt on every rebuild
  String? _promptDocId;
  bool _showBaseline = false;

  void _record(String uid, List<MoodSignal> signals, PromptResult r) {
    final key = '${signals.isEmpty ? '' : signals.first.dateKey}:${signals.length}:${r.theme ?? r.abstainReason}';
    if (key == _lastRecordedKey) return;
    _lastRecordedKey = key;
    final s = context.read<AppServices>();
    s.analytics.aiPromptShown(r.abstained ? 'abstain_${r.abstainReason}' : r.theme!);
    if (!r.abstained) {
      s.moods.recordPrompt(uid, signals, r).then<void>((ref) => _promptDocId = ref.id).catchError((Object _) {});
    }
  }

  @override
  Widget build(BuildContext context) {
    final uid = context.watch<AuthService>().user!.uid;
    final services = context.read<AppServices>();
    final rc = context.watch<RemoteConfigService>();
    final today = dateKeyFor(DateTime.now());

    return Scaffold(
      appBar: AppBar(title: Text(rc.seasonalTheme == 'winter' ? 'Today ❄' : 'Today')),
      body: StreamBuilder<List<MoodEntry>>(
        stream: services.moods.watch(uid),
        builder: (context, snap) {
          if (snap.hasError) {
            return _Message('Could not load your check-ins. ${snap.error is Exception ? 'Check your connection.' : ''}');
          }
          if (!snap.hasData) return const Center(child: CircularProgressIndicator());
          final entries = snap.data!;
          final todayEntry = entries.where((e) => e.dateKey == today).firstOrNull;
          final signals = toSignals(entries);

          PromptResult result;
          if (!rc.aiPromptsEnabled) {
            result = PromptResult.abstain('disabled', 'Personalized prompts are turned off right now.');
          } else {
            result = _showBaseline ? baselinePrompt(signals) : _engine.generate(signals);
            if (!_showBaseline) _record(uid, signals.take(14).toList(), result);
          }

          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Card(
                child: ListTile(
                  key: const Key('today-mood'),
                  leading: Text(todayEntry == null ? '•' : MoodScale.faces[todayEntry.score - 1], style: const TextStyle(fontSize: 32)),
                  title: Text(todayEntry == null ? 'You have not checked in today' : 'Today: ${MoodScale.labels[todayEntry.score - 1]}'),
                  subtitle: Text(todayEntry == null ? 'Tap to log how you feel' : 'Tap to revise today\'s entry'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => context.push('/mood'),
                ),
              ),
              const SizedBox(height: 8),
              PromptCard(
                result: result,
                showBaseline: _showBaseline,
                onOpenResources: () => context.go('/resources'),
                onUse: result.abstained
                    ? null
                    : () {
                        services.analytics.aiPromptUsed(result.theme!);
                        context.push('/journal/new', extra: result.prompt);
                      },
                onRate: result.abstained || _showBaseline
                    ? null
                    : (helpful) {
                        services.analytics.aiPromptRated(helpful);
                        final id = _promptDocId;
                        if (id != null) services.moods.ratePrompt(uid, id, helpful);
                        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Thanks for the feedback.')));
                      },
              ),
              SwitchListTile(
                key: const Key('baseline-toggle'),
                title: const Text('Compare: fixed baseline prompt'),
                subtitle: const Text('Shows the non-AI baseline used in the evaluation'),
                value: _showBaseline,
                onChanged: rc.aiPromptsEnabled ? (v) => setState(() => _showBaseline = v) : null,
              ),
              if (entries.isEmpty)
                const _Message('Welcome! Your first check-in takes about 10 seconds.'),
            ],
          );
        },
      ),
    );
  }
}

class _Message extends StatelessWidget {
  const _Message(this.text);
  final String text;
  @override
  Widget build(BuildContext context) =>
      Padding(padding: const EdgeInsets.all(24), child: Text(text, textAlign: TextAlign.center));
}
