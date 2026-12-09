import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/providers.dart';
import '../../core/strings.dart';
import '../../core/widgets.dart';

const _palette = [0xFF2F80ED, 0xFF27AE60, 0xFFF2994A, 0xFF9B51E0, 0xFFEB5757, 0xFF00A3A3];

class SubjectsPage extends ConsumerWidget {
  const SubjectsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = S.of(context);
    final subjects = ref.watch(subjectsProvider);
    return Scaffold(
      appBar: AppBar(title: Text(s.t('subjects'))),
      floatingActionButton: FloatingActionButton(
        child: const Icon(Icons.add),
        onPressed: () async {
          final r = await formDialog(context, s.t('add'), [
            (key: 'name', label: s.t('name'), number: false),
            (key: 'goal', label: s.t('weeklyGoal'), number: true),
          ]);
          if (r == null || r['name']!.isEmpty) return;
          final count = subjects.valueOrNull?.length ?? 0;
          await ref.read(repoProvider).addSubject(r['name']!,
              _palette[count % _palette.length], int.tryParse(r['goal']!) ?? 0);
        },
      ),
      body: subjects.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('$e')),
        data: (list) => list.isEmpty
            ? const EmptyState()
            : ListView(children: [
                for (final x in list)
                  ListTile(
                    leading: CircleAvatar(backgroundColor: Color(x.colorValue)),
                    title: Text(x.name),
                    subtitle: x.weeklyGoalMinutes > 0
                        ? Text('${s.t('goal')}: ${x.weeklyGoalMinutes} ${s.t('min')}')
                        : null,
                    trailing: IconButton(
                      icon: const Icon(Icons.delete_outline),
                      tooltip: s.t('delete'),
                      onPressed: () => ref.read(repoProvider).deleteSubject(x.id),
                    ),
                  ),
              ]),
      ),
    );
  }
}
