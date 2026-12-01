import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../logic/date_keys.dart';
import '../models/mood_entry.dart';
import '../services/app_services.dart';
import '../services/auth_service.dart';
import '../widgets/trends_view.dart';

class TrendsScreen extends StatelessWidget {
  const TrendsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final uid = context.watch<AuthService>().user!.uid;
    final s = context.read<AppServices>();
    return Scaffold(
      appBar: AppBar(title: const Text('Trends')),
      body: StreamBuilder<Map<String, dynamic>?>(
        // Streak computed by the onMoodWritten Cloud Function when it runs;
        // otherwise the same calculation runs on the device.
        stream: s.moods.watchStats(uid),
        builder: (context, stats) => StreamBuilder<List<MoodEntry>>(
          stream: s.moods.watch(uid),
          builder: (context, snap) {
            if (snap.hasError) return const Center(child: Text('Could not load trends. Check your connection.'));
            if (!snap.hasData) return const Center(child: CircularProgressIndicator());
            return TrendsView(
              entries: snap.data!,
              todayKey: dateKeyFor(DateTime.now()),
              serverStreak: (stats.data?['currentStreak'] as num?)?.toInt(),
            );
          },
        ),
      ),
    );
  }
}
