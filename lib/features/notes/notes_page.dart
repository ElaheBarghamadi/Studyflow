import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/providers.dart';
import '../../core/strings.dart';
import '../../core/widgets.dart';

class NotesPage extends ConsumerWidget {
  const NotesPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = S.of(context);
    final notes = ref.watch(notesProvider);
    final repo = ref.read(repoProvider);
    final fields = [
      (key: 'title', label: s.t('title'), number: false),
      (key: 'body', label: s.t('body'), number: false),
    ];
    return Scaffold(
      appBar: AppBar(title: Text(s.t('notes'))),
      floatingActionButton: FloatingActionButton(
        tooltip: s.t('addNote'),
        child: const Icon(Icons.add),
        onPressed: () async {
          final r = await formDialog(context, s.t('addNote'), fields);
          if (r == null || r['title']!.trim().isEmpty) {
            return;
          }
          await repo.addNote(r['title']!.trim(), r['body']!);
        },
      ),
      body: notes.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('$e')),
        data: (list) => list.isEmpty
            ? const EmptyState()
            : ListView(children: [
                for (final n in list)
                  ListTile(
                    title: Text(n.title),
                    subtitle: n.body.isEmpty
                        ? null
                        : Text(n.body,
                            maxLines: 2, overflow: TextOverflow.ellipsis),
                    onTap: () async {
                      final r = await formDialog(context, s.t('notes'), fields,
                          initial: {'title': n.title, 'body': n.body});
                      if (r == null || r['title']!.trim().isEmpty) {
                        return;
                      }
                      await repo.updateNote(
                          n.id, r['title']!.trim(), r['body']!);
                    },
                    trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                      IconButton(
                        icon: const Icon(Icons.edit_outlined),
                        tooltip: s.t('save'),
                        onPressed: () async {
                          final r = await formDialog(
                              context, s.t('notes'), fields,
                              initial: {'title': n.title, 'body': n.body});
                          if (r == null || r['title']!.trim().isEmpty) {
                            return;
                          }
                          await repo.updateNote(
                              n.id, r['title']!.trim(), r['body']!);
                        },
                      ),
                      IconButton(
                        icon: const Icon(Icons.delete_outline),
                        tooltip: s.t('delete'),
                        onPressed: () async {
                          if (!await confirmDelete(context)) {
                            return;
                          }
                          await repo.deleteNote(n.id);
                        },
                      ),
                    ]),
                  ),
              ]),
      ),
    );
  }
}
