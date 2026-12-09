import 'package:flutter/material.dart';
import 'strings.dart';

typedef FormField_ = ({String key, String label, bool number});

Future<Map<String, String>?> formDialog(
    BuildContext context, String title, List<FormField_> fields,
    {Map<String, String> initial = const {}}) {
  final s = S.of(context);
  final ctrls = {
    for (final f in fields) f.key: TextEditingController(text: initial[f.key] ?? ''),
  };
  return showDialog<Map<String, String>>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          for (final f in fields)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: TextField(
                controller: ctrls[f.key],
                keyboardType: f.number ? TextInputType.number : TextInputType.multiline,
                maxLines: f.key == 'body' ? 5 : 1,
                decoration: InputDecoration(labelText: f.label),
              ),
            ),
        ]),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx), child: Text(s.t('cancel'))),
        FilledButton(
          onPressed: () => Navigator.pop(ctx, {
            for (final e in ctrls.entries) e.key: e.value.text.trim(),
          }),
          child: Text(s.t('save')),
        ),
      ],
    ),
  );
}

Future<DateTime?> pickDate(BuildContext context) => showDatePicker(
      context: context,
      initialDate: DateTime.now(),
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
    );

class EmptyState extends StatelessWidget {
  const EmptyState({super.key});
  @override
  Widget build(BuildContext context) =>
      Center(child: Text(S.of(context).t('empty')));
}
