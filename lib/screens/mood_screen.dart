import 'package:flutter/material.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../logic/date_keys.dart';
import '../logic/reminder_policy.dart';
import '../models/mood_entry.dart';
import '../services/app_services.dart';
import '../services/auth_service.dart';
import '../widgets/mood_scale.dart';

/// One check-in per local day. Opening this screen again the same day loads
/// the existing entry so saving revises it instead of duplicating it.
class MoodScreen extends StatefulWidget {
  const MoodScreen({super.key});
  @override
  State<MoodScreen> createState() => _MoodScreenState();
}

class _MoodScreenState extends State<MoodScreen> {
  final _note = TextEditingController();
  final _tags = <String>{};
  int? _score;
  bool _existing = false;
  bool _loading = true;
  bool _saving = false;
  String? _error;
  late final String _dateKey = dateKeyFor(DateTime.now());

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final s = context.read<AppServices>();
    final uid = context.read<AuthService>().user!.uid;
    try {
      final list = await s.moods.watch(uid, limit: 1).first;
      final e = list.where((m) => m.dateKey == _dateKey).firstOrNull;
      if (e != null) {
        _score = e.score;
        _tags.addAll(e.tags);
        _note.text = e.note;
        _existing = true;
      }
    } catch (_) {/* start blank */}
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _save() async {
    final err = MoodEntry.validate(score: _score, tags: _tags.toList(), note: _note.text);
    if (err != null) {
      setState(() => _error = err);
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    final s = context.read<AppServices>();
    final uid = context.read<AuthService>().user!.uid;
    String tz = 'UTC';
    try {
      tz = (await FlutterTimezone.getLocalTimezone()).identifier;
    } catch (_) {}
    final entry = MoodEntry(dateKey: _dateKey, score: _score!, tags: _tags.toList(), note: _note.text.trim(), timezone: tz);
    // Don't await the server: with offline persistence the write is queued
    // locally and syncs later, so the UI must not hang without a network.
    s.moods.save(uid, entry).catchError((e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Save failed: $e')));
    });
    s.analytics.moodLogged(revised: _existing, tagCount: _tags.length);
    // Checked in: skip the rest of today's reminders (fatigue control).
    _rescheduleAfterCheckIn(uid);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(_existing ? 'Today\'s check-in updated.' : 'Check-in saved.')));
    context.canPop() ? context.pop() : context.go('/');
  }

  Future<void> _rescheduleAfterCheckIn(String uid) async {
    final s = context.read<AppServices>();
    try {
      final profile = await s.profile.watch(uid).first;
      final settings = ReminderSettings.fromMap(profile?['reminders'] as Map<String, dynamic>?);
      await s.notifications.schedule(settings, checkedInToday: true);
      await s.profile.logReminder(uid, dateKey: _dateKey, d: const ReminderDecision.suppress('already_checked_in'), source: 'local');
    } catch (_) {}
  }

  Future<void> _delete() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Delete today\'s check-in?'),
        content: const Text('This permanently removes the entry.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Delete')),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    final uid = context.read<AuthService>().user!.uid;
    context.read<AppServices>().moods.delete(uid, _dateKey);
    context.canPop() ? context.pop() : context.go('/');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(_existing ? 'Revise today' : 'Check in'),
        actions: [
          if (_existing) IconButton(tooltip: 'Delete', onPressed: _delete, icon: const Icon(Icons.delete_outline)),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Text('How are you feeling today ($_dateKey)?', style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: 12),
                MoodScale(value: _score, onChanged: (v) => setState(() => _score = v)),
                const SizedBox(height: 20),
                Text('What is it about? (up to 5)', style: Theme.of(context).textTheme.titleSmall),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  children: [
                    for (final t in kMoodTags)
                      FilterChip(
                        label: Text(t),
                        selected: _tags.contains(t),
                        onSelected: (on) => setState(() => on ? _tags.add(t) : _tags.remove(t)),
                      ),
                  ],
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: _note,
                  maxLength: MoodEntry.maxNoteLength,
                  maxLines: 3,
                  decoration: const InputDecoration(
                    labelText: 'Short note (optional, private)',
                    helperText: 'Notes are never used for reflection prompts.',
                    border: OutlineInputBorder(),
                  ),
                ),
                if (_error != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(_error!, key: const Key('mood-error'), style: TextStyle(color: Theme.of(context).colorScheme.error)),
                  ),
                const SizedBox(height: 16),
                FilledButton(
                  key: const Key('save-mood'),
                  onPressed: _saving ? null : _save,
                  child: Text(_existing ? 'Update check-in' : 'Save check-in'),
                ),
              ],
            ),
    );
  }
}
