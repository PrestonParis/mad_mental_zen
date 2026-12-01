import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../models/journal_entry.dart';
import '../services/app_services.dart';
import '../services/auth_service.dart';

class JournalListScreen extends StatelessWidget {
  const JournalListScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final uid = context.watch<AuthService>().user!.uid;
    final repo = context.read<AppServices>().journal;
    final fmt = DateFormat.yMMMd().add_jm();
    return Scaffold(
      appBar: AppBar(title: const Text('Journal')),
      floatingActionButton: FloatingActionButton.extended(
        key: const Key('new-entry'),
        onPressed: () => context.push('/journal/new'),
        icon: const Icon(Icons.edit),
        label: const Text('New entry'),
      ),
      body: StreamBuilder<List<JournalEntry>>(
        stream: repo.watch(uid),
        builder: (context, snap) {
          if (snap.hasError) return const Center(child: Text('Could not load your journal. Check your connection.'));
          if (!snap.hasData) return const Center(child: CircularProgressIndicator());
          final entries = snap.data!;
          if (entries.isEmpty) {
            return const Center(
              key: Key('journal-empty'),
              child: Padding(
                padding: EdgeInsets.all(32),
                child: Text('No entries yet. Your journal is private: only you can read it.', textAlign: TextAlign.center),
              ),
            );
          }
          return ListView.separated(
            padding: const EdgeInsets.only(bottom: 88),
            itemCount: entries.length,
            separatorBuilder: (_, _) => const Divider(height: 1),
            itemBuilder: (context, i) {
              final e = entries[i];
              return Dismissible(
                key: ValueKey(e.id),
                direction: DismissDirection.endToStart,
                background: Container(
                  color: Theme.of(context).colorScheme.errorContainer,
                  alignment: Alignment.centerRight,
                  padding: const EdgeInsets.only(right: 24),
                  child: const Icon(Icons.delete),
                ),
                confirmDismiss: (_) => showDialog<bool>(
                  context: context,
                  builder: (c) => AlertDialog(
                    title: const Text('Delete this entry?'),
                    content: const Text('This cannot be undone.'),
                    actions: [
                      TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancel')),
                      FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Delete')),
                    ],
                  ),
                ),
                onDismissed: (_) => repo.delete(uid, e),
                child: ListTile(
                  leading: e.imagePath != null ? const Icon(Icons.photo_outlined) : const Icon(Icons.notes),
                  title: Text(e.title.isEmpty ? '(untitled)' : e.title, maxLines: 1, overflow: TextOverflow.ellipsis),
                  subtitle: Text(
                    '${e.updatedAt == null ? 'Saving…' : fmt.format(e.updatedAt!)}  ·  ${e.body.replaceAll('\n', ' ')}',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  onTap: () => context.push('/journal/${e.id}'),
                ),
              );
            },
          );
        },
      ),
    );
  }
}
