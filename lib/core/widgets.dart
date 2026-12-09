import 'package:flutter/material.dart';
import 'strings.dart';

typedef FormSpec = ({String key, String label, bool number});

/// Shows a small form. Returns the trimmed values, or null when cancelled.
Future<Map<String, String>?> formDialog(
  BuildContext context,
  String title,
  List<FormSpec> fields, {
  Map<String, String> initial = const {},
}) {
  final s = S.of(context);
  final ctrls = {
    for (final f in fields)
      f.key: TextEditingController(text: initial[f.key] ?? ''),
  };
  return showDialog<Map<String, String>>(
    context: context,
    builder: (ctx) {
      final formKey = GlobalKey<FormState>();
      return AlertDialog(
        title: Text(title),
        content: Form(
          key: formKey,
          child: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              for (final f in fields)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: TextFormField(
                    controller: ctrls[f.key],
                    autofocus: f == fields.first,
                    keyboardType: f.number
                        ? const TextInputType.numberWithOptions(decimal: true)
                        : f.key == 'body'
                            ? TextInputType.multiline
                            : TextInputType.text,
                    maxLines: f.key == 'body' ? 5 : 1,
                    textInputAction: f == fields.last
                        ? TextInputAction.done
                        : TextInputAction.next,
                    decoration: InputDecoration(labelText: f.label),
                    validator: (v) {
                      final text = (v ?? '').trim();
                      // Only the first field (the name/title) is mandatory.
                      if (f == fields.first && text.isEmpty) {
                        return s.t('required');
                      }
                      if (f.number &&
                          text.isNotEmpty &&
                          double.tryParse(text) == null) {
                        return s.t('invalidNumber');
                      }
                      return null;
                    },
                    onFieldSubmitted: (_) {
                      if (f == fields.last &&
                          formKey.currentState!.validate()) {
                        Navigator.pop(ctx, {
                          for (final e in ctrls.entries)
                            e.key: e.value.text.trim(),
                        });
                      }
                    },
                  ),
                ),
            ]),
          ),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx), child: Text(s.t('cancel'))),
          FilledButton(
            onPressed: () {
              if (!formKey.currentState!.validate()) {
                return;
              }
              Navigator.pop(ctx, {
                for (final e in ctrls.entries) e.key: e.value.text.trim(),
              });
            },
            child: Text(s.t('save')),
          ),
        ],
      );
    },
  );
}

Future<DateTime?> pickDate(BuildContext context) => showDatePicker(
      context: context,
      initialDate: DateTime.now(),
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
    );

/// Simple yes/no dialog. Returns false when dismissed.
Future<bool> confirm(
  BuildContext context, {
  required String title,
  required String message,
  required String okLabel,
}) async {
  final s = S.of(context);
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: Text(message),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(s.t('cancel'))),
        FilledButton(
            onPressed: () => Navigator.pop(ctx, true), child: Text(okLabel)),
      ],
    ),
  );
  return ok ?? false;
}

Future<bool> confirmDelete(BuildContext context) {
  final s = S.of(context);
  return confirm(context,
      title: s.t('delete'),
      message: s.t('confirmDelete'),
      okLabel: s.t('delete'));
}

class EmptyState extends StatelessWidget {
  const EmptyState({super.key});
  @override
  Widget build(BuildContext context) =>
      Center(child: Text(S.of(context).t('empty')));
}
