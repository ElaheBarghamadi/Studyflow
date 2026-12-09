import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/design.dart';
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
    Future<void> add() async {
      final r = await formDialog(context, s.t('addNote'), fields);
      if (r == null || r['title']!.trim().isEmpty) {
        return;
      }
      await repo.addNote(r['title']!.trim(), r['body']!);
    }

    return Scaffold(
      floatingActionButton: NAddButton(tooltip: s.t('addNote'), onPressed: add),
      body: Column(
        children: [
          NPageHeader(title: s.t('notes')),
          Expanded(
            child: notes.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (e, _) => Center(child: Text('$e')),
              data: (list) => list.isEmpty
                  ? EmptyState(
                      icon: Icons.sticky_note_2_outlined,
                      action: NButton(
                        label: s.t('addNote'),
                        icon: Icons.add,
                        onPressed: add,
                      ),
                    )
                  : ListView(
                      padding: const EdgeInsets.fromLTRB(
                        N.pagePad,
                        10,
                        N.pagePad,
                        N.listBottom,
                      ),
                      children: [
                        for (var i = 0; i < list.length; i++)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 14),
                            child: NBox(
                              color: i % 3 == 0
                                  ? N.lime
                                  : (i % 3 == 1 ? N.white : N.pink),
                              padding: const EdgeInsets.fromLTRB(14, 14, 8, 14),
                              onTap: () async {
                                final n = list[i];
                                final r = await formDialog(
                                  context,
                                  s.t('notes'),
                                  fields,
                                  initial: {'title': n.title, 'body': n.body},
                                );
                                if (r == null || r['title']!.trim().isEmpty) {
                                  return;
                                }
                                await repo.updateNote(
                                  n.id,
                                  r['title']!.trim(),
                                  r['body']!,
                                );
                              },
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          list[i].title,
                                          style: N.title.copyWith(fontSize: 16),
                                        ),
                                        if (list[i].body.isNotEmpty)
                                          Padding(
                                            padding: const EdgeInsets.only(
                                              top: 4,
                                            ),
                                            child: Text(
                                              list[i].body,
                                              maxLines: 3,
                                              overflow: TextOverflow.ellipsis,
                                              style: N.body.copyWith(
                                                fontSize: 13,
                                              ),
                                            ),
                                          ),
                                      ],
                                    ),
                                  ),
                                  IconButton(
                                    icon: Icon(
                                      Icons.delete_outline,
                                      color: N.ink,
                                    ),
                                    tooltip: s.t('delete'),
                                    onPressed: () async {
                                      if (!await confirmDelete(context)) return;
                                      await repo.deleteNote(list[i].id);
                                    },
                                  ),
                                ],
                              ),
                            ),
                          ),
                      ],
                    ),
            ),
          ),
        ],
      ),
    );
  }
}
