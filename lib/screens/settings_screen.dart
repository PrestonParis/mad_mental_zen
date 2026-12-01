import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../config/env.dart';
import '../logic/date_keys.dart';
import '../logic/reminder_policy.dart';
import '../services/app_services.dart';
import '../services/auth_service.dart';
import '../services/notification_service.dart';
import '../services/remote_config_service.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});
  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  ReminderSettings? _draft;
  bool _tips = false;
  bool _busy = false;

  late final AppServices _s = context.read<AppServices>();
  late final String _uid = context.read<AuthService>().user!.uid;

  void _snack(String m) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));

  Future<void> _saveReminders(ReminderSettings s) async {
    final err = s.validate();
    if (err != null) {
      _snack(err);
      return;
    }
    if (s.enabled && !await _s.notifications.requestPermission()) {
      _snack('Notifications are blocked in system settings, so reminders cannot be shown.');
    }
    final checkedIn = (await _s.moods.watch(_uid, limit: 1).first).any((e) => e.dateKey == dateKeyFor(DateTime.now()));
    final slots = await _s.notifications.schedule(s, checkedInToday: checkedIn);
    await _s.profile.saveRemindersRaw(_uid, {...s.toMap(), 'tips': _tips});
    // Store the FCM token so the server can send streak/reminder pushes.
    final token = await _s.notifications.fcmToken();
    if (token != null) await _s.profile.saveFcmToken(_uid, token);
    if (!mounted) return;
    setState(() => _draft = null);
    _snack(slots.isEmpty
        ? 'Reminders off.'
        : 'Scheduled daily at ${slots.map((t) => '${t.$1.toString().padLeft(2, '0')}:${t.$2.toString().padLeft(2, '0')}').join(', ')}.');
  }

  /// Runs the reminder policy right now and shows (or suppresses) a reminder,
  /// logging the decision. Demonstrates quiet hours and the daily cap.
  Future<void> _testReminder(ReminderSettings s) async {
    final now = DateTime.now();
    final key = dateKeyFor(now);
    final delivered = await _s.profile.deliveredCount(_uid, key);
    final checkedIn = (await _s.moods.watch(_uid, limit: 1).first).any((e) => e.dateKey == key);
    final d = decideReminder(settings: s, localNow: now, deliveredToday: delivered, checkedInToday: checkedIn);
    if (d.deliver) {
      await _s.notifications.showNow(title: 'How are you today?', body: 'Take 10 seconds to log your mood.');
    }
    await _s.profile.logReminder(_uid, dateKey: key, d: d, source: 'test');
    _s.analytics.reminderDecision(d.reason);
    if (mounted) _snack(d.explanation);
  }

  Future<void> _deleteAll() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Delete all my data?'),
        content: const Text('Every mood check-in, journal entry, photo and saved resource will be permanently deleted. You will be signed out.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancel')),
          FilledButton(key: const Key('confirm-delete-all'), onPressed: () => Navigator.pop(c, true), child: const Text('Delete everything')),
        ],
      ),
    );
    if (ok != true) return;
    setState(() => _busy = true);
    try {
      final via = await _s.profile.deleteAllData(_uid);
      if (!mounted) return;
      _snack(via == 'server' ? 'All data deleted by the server.' : 'All data deleted.');
      await context.read<AuthService>().signOut();
    } catch (e) {
      if (mounted) _snack('Deletion failed: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthService>();
    final rc = context.watch<RemoteConfigService>();
    final t = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: StreamBuilder<Map<String, dynamic>?>(
        stream: _s.profile.watch(_uid),
        builder: (context, snap) {
          final profile = snap.data;
          final saved = ReminderSettings.fromMap(profile?['reminders'] as Map<String, dynamic>?);
          final r = _draft ?? saved;
          _tips = (profile?['reminders'] as Map?)?['tips'] == true;
          final isAdmin = profile?['role'] == 'admin';
          void edit(ReminderSettings n) => setState(() => _draft = n);
          String hh(int h) => '${h.toString().padLeft(2, '0')}:00';

          return ListView(
            padding: const EdgeInsets.all(12),
            children: [
              Text('Reminders', style: t.titleMedium),
              SwitchListTile(
                title: const Text('Daily check-in reminder'),
                value: r.enabled,
                onChanged: (v) => edit(r.copyWith(enabled: v)),
              ),
              ListTile(
                title: const Text('Reminder time'),
                trailing: Text('${r.hour.toString().padLeft(2, '0')}:${r.minute.toString().padLeft(2, '0')}'),
                onTap: () async {
                  final p = await showTimePicker(context: context, initialTime: TimeOfDay(hour: r.hour, minute: r.minute));
                  if (p != null) edit(r.copyWith(hour: p.hour, minute: p.minute));
                },
              ),
              ListTile(
                title: const Text('Quiet hours'),
                subtitle: const Text('No reminders during this window'),
                trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                  DropdownButton<int>(
                    value: r.quietStartHour,
                    items: [for (var h = 0; h < 24; h++) DropdownMenuItem(value: h, child: Text(hh(h)))],
                    onChanged: (v) => edit(r.copyWith(quietStartHour: v)),
                  ),
                  const Text(' – '),
                  DropdownButton<int>(
                    value: r.quietEndHour,
                    items: [for (var h = 0; h < 24; h++) DropdownMenuItem(value: h, child: Text(hh(h)))],
                    onChanged: (v) => edit(r.copyWith(quietEndHour: v)),
                  ),
                ]),
              ),
              ListTile(
                title: const Text('Max reminders per day'),
                trailing: SegmentedButton<int>(
                  segments: const [
                    ButtonSegment(value: 1, label: Text('1')),
                    ButtonSegment(value: 2, label: Text('2')),
                    ButtonSegment(value: 3, label: Text('3')),
                  ],
                  selected: {r.dailyCap},
                  onSelectionChanged: (v) => edit(r.copyWith(dailyCap: v.first)),
                ),
              ),
              Text(
                'Planned: ${NotificationService.plannedSlots(r).map((s) => hh(s.$1)).join(', ').ifEmpty('none')}. '
                'Reminders already sent today count toward the cap, and none are sent after you check in.',
                style: t.bodySmall,
              ),
              const SizedBox(height: 8),
              Wrap(spacing: 8, children: [
                FilledButton(
                  key: const Key('save-reminders'),
                  onPressed: _draft == null ? null : () => _saveReminders(r),
                  child: const Text('Save reminders'),
                ),
                OutlinedButton(key: const Key('test-reminder'), onPressed: () => _testReminder(saved), child: const Text('Test reminder now')),
              ]),
              SwitchListTile(
                title: const Text('Weekly wellness tips (push)'),
                subtitle: const Text('Subscribe to the "wellness_tips" FCM topic'),
                value: _tips,
                onChanged: (v) async {
                  await _s.notifications.setTipsSubscription(v);
                  final m = {...saved.toMap(), 'tips': v};
                  // keep the tips flag alongside the reminder settings
                  await _s.profile.saveRemindersRaw(_uid, m);
                },
              ),
              ExpansionTile(
                title: const Text('Reminder log'),
                subtitle: const Text('Why each reminder was sent or skipped'),
                children: [
                  StreamBuilder<List<Map<String, dynamic>>>(
                    stream: _s.profile.watchReminderLog(_uid),
                    builder: (context, log) {
                      final items = log.data ?? const [];
                      if (items.isEmpty) return const ListTile(title: Text('No reminders yet.'));
                      return Column(children: [
                        for (final l in items)
                          ListTile(
                            dense: true,
                            leading: Icon(l['delivered'] == true ? Icons.notifications_active : Icons.notifications_off),
                            title: Text('${l['dateKey']}  ${l['reason']}'),
                            subtitle: Text('source: ${l['source']}${l['delivery'] != null ? ', ${l['delivery']}' : ''}'),
                          ),
                      ]);
                    },
                  ),
                ],
              ),
              const Divider(),
              Text('Account', style: t.titleMedium),
              ListTile(title: Text(auth.user?.email ?? 'Google account'), subtitle: Text('Role: ${profile?['role'] ?? 'user'}')),
              if (isAdmin)
                ListTile(
                  leading: const Icon(Icons.admin_panel_settings),
                  title: const Text('Publish default resources (admin)'),
                  onTap: () => _s.resources.publishDefaults().then((_) => _snack('Resources published.'), onError: (e) => _snack('Failed: $e')),
                ),
              ListTile(leading: const Icon(Icons.logout), title: const Text('Sign out'), onTap: () => auth.signOut()),
              ListTile(
                key: const Key('delete-all'),
                leading: Icon(Icons.delete_forever, color: Theme.of(context).colorScheme.error),
                title: const Text('Delete all my data'),
                enabled: !_busy,
                onTap: _deleteAll,
              ),
              const Divider(),
              Text('About this build', style: t.titleMedium),
              ListTile(
                dense: true,
                title: const Text('Remote Config'),
                subtitle: Text('ai_prompts_enabled=${rc.aiPromptsEnabled}, seasonal_theme=${rc.seasonalTheme}, '
                    'journal_photos_enabled=${rc.journalPhotosEnabled}'),
              ),
              ListTile(
                dense: true,
                title: const Text('Backend'),
                subtitle: Text(Env.useEmulators
                    ? 'Auth/Firestore/Storage/Functions: local emulators at ${Env.emulatorHost}'
                    : 'Auth/Firestore: Firebase (production). Photos and Cloud Functions need the emulator build.'),
              ),
              ListTile(
                key: const Key('test-crash'),
                leading: const Icon(Icons.bug_report_outlined),
                title: const Text('Send test crash to Crashlytics'),
                subtitle: const Text('Closes the app; the report appears in the console after relaunch.'),
                onTap: () async {
                  await FirebaseCrashlytics.instance.setCustomKey('demo', 'forced_test_crash');
                  FirebaseCrashlytics.instance.crash();
                },
              ),
            ],
          );
        },
      ),
    );
  }
}

extension on String {
  String ifEmpty(String other) => isEmpty ? other : this;
}
