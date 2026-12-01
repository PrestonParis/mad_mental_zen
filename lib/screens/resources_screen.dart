import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../models/resource_item.dart';
import '../services/app_services.dart';
import '../services/auth_service.dart';

class ResourcesScreen extends StatefulWidget {
  const ResourcesScreen({super.key});
  @override
  State<ResourcesScreen> createState() => _ResourcesScreenState();
}

class _ResourcesScreenState extends State<ResourcesScreen> {
  String? _category; // null = all
  bool _savedOnly = false;

  @override
  Widget build(BuildContext context) {
    final uid = context.watch<AuthService>().user!.uid;
    final repo = context.read<AppServices>().resources;
    final t = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Resources')),
      body: Column(children: [
        // Crisis disclosure is always visible, regardless of filters.
        Card(
          key: const Key('crisis-banner'),
          color: Theme.of(context).colorScheme.errorContainer,
          margin: const EdgeInsets.all(12),
          child: const Padding(
            padding: EdgeInsets.all(12),
            child: Text(
              'In crisis or thinking about harming yourself? Call or text 988 (US) or call 911. '
              'Mental Zen is not a crisis or clinical service.',
            ),
          ),
        ),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Row(children: [
            FilterChip(label: const Text('Saved'), selected: _savedOnly, onSelected: (v) => setState(() => _savedOnly = v)),
            const SizedBox(width: 8),
            ChoiceChip(label: const Text('All'), selected: _category == null, onSelected: (_) => setState(() => _category = null)),
            for (final c in ResourceItem.categories) ...[
              const SizedBox(width: 8),
              ChoiceChip(label: Text(c), selected: _category == c, onSelected: (_) => setState(() => _category = c)),
            ],
          ]),
        ),
        Expanded(
          child: StreamBuilder<Set<String>>(
            stream: repo.watchSaved(uid),
            builder: (context, savedSnap) {
              final saved = savedSnap.data ?? const <String>{};
              return StreamBuilder(
                stream: repo.watch(),
                builder: (context, snap) {
                  if (!snap.hasData) return const Center(child: CircularProgressIndicator());
                  final data = snap.data!;
                  final items = data.items
                      .where((r) => _category == null || r.category == _category)
                      .where((r) => !_savedOnly || saved.contains(r.id))
                      .toList();
                  return ListView(
                    padding: const EdgeInsets.all(12),
                    children: [
                      if (!data.fromServer)
                        Text('Showing the built-in resource list.', style: t.bodySmall),
                      if (items.isEmpty)
                        const Padding(
                          key: Key('resources-empty'),
                          padding: EdgeInsets.all(24),
                          child: Text('Nothing here yet. Try another category or save a resource.', textAlign: TextAlign.center),
                        ),
                      for (final r in items)
                        Card(
                          child: ListTile(
                            title: Text(r.title),
                            subtitle: Text('${r.summary}\nSource: ${r.source}'),
                            isThreeLine: true,
                            onTap: () {
                              context.read<AppServices>().analytics.resourceOpened(r.category);
                              Clipboard.setData(ClipboardData(text: r.url));
                              ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Link copied: ${r.url}')));
                            },
                            trailing: IconButton(
                              tooltip: saved.contains(r.id) ? 'Remove from saved' : 'Save',
                              icon: Icon(saved.contains(r.id) ? Icons.bookmark : Icons.bookmark_border),
                              onPressed: () => repo.setSaved(uid, r.id, !saved.contains(r.id)),
                            ),
                          ),
                        ),
                    ],
                  );
                },
              );
            },
          ),
        ),
      ]),
    );
  }
}
