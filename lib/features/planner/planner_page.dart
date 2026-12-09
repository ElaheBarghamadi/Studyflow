import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/format.dart';
import '../../core/providers.dart';
import '../../core/strings.dart';
import '../../core/widgets.dart';

class PlannerPage extends ConsumerWidget {
  const PlannerPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = S.of(context);
    final tasks = ref.watch(tasksProvider);
    final repo = ref.read(repoProvider);
    final now = ref.watch(clockProvider).valueOrNull ?? DateTime.now();
    final today = startOfDay(now);

    return Scaffold(
      appBar: AppBar(title: Text(s.t('planner'))),
      floatingActionButton: FloatingActionButton(
        tooltip: s.t('addTask'),
        child: const Icon(Icons.add),
        onPressed: () async {
          final r = await formDialog(context, s.t('addTask'),
              [(key: 'title', label: s.t('title'), number: false)]);
          if (r == null || r['title']!.trim().isEmpty || !context.mounted) {
            return;
          }
          final due = await pickDate(context); // optional: cancel = no due date
          await repo.addTask(r['title']!.trim(), due);
        },
      ),
      body: tasks.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('$e')),
        data: (list) {
          if (list.isEmpty) return const EmptyState();
          return ListView.builder(
            itemCount: list.length,
            itemBuilder: (context, i) {
              final t = list[i];
              final overdue = !t.done &&
                  t.dueDate != null &&
                  startOfDay(t.dueDate!).isBefore(today);
              return CheckboxListTile(
                value: t.done,
                onChanged: (_) => repo.toggleTask(t),
                title: Text(t.title,
                    style: t.done
                        ? const TextStyle(
                            decoration: TextDecoration.lineThrough)
                        : null),
                subtitle: t.dueDate == null
                    ? null
                    : Text(
                        fmtDate(t.dueDate!, jalali: s.isFa),
                        style: overdue
                            ? TextStyle(
                                color: Theme.of(context).colorScheme.error)
                            : null,
                      ),
                secondary: IconButton(
                  icon: const Icon(Icons.delete_outline),
                  tooltip: s.t('delete'),
                  onPressed: () async {
                    if (!await confirmDelete(context)) {
                      return;
                    }
                    await repo.deleteTask(t.id);
                  },
                ),
              );
            },
          );
        },
      ),
    );
  }
}
