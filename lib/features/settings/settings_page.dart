import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/format.dart';
import '../../core/providers.dart';
import '../../core/strings.dart';
import '../../core/widgets.dart';

class SettingsPage extends ConsumerWidget {
  const SettingsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = S.of(context);
    final repo = ref.read(repoProvider);
    final locale = ref.watch(localeProvider);
    final dark = ref.watch(themeModeProvider) == ThemeMode.dark;
    final goal = ref.watch(dailyGoalProvider);

    void toast(String msg) {
      if (!context.mounted) {
        return;
      }
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(msg)));
    }

    return Scaffold(
      appBar: AppBar(title: Text(s.t('settings'))),
      body: ListView(children: [
        ListTile(
          title: Text(s.t('language')),
          trailing: SegmentedButton<String>(
            segments: const [
              ButtonSegment(value: 'fa', label: Text('فارسی')),
              ButtonSegment(value: 'en', label: Text('English')),
            ],
            selected: {locale.languageCode},
            onSelectionChanged: (v) {
              if (v.first == locale.languageCode) {
                return;
              }
              ref.read(localeProvider.notifier).state = Locale(v.first);
              repo.setSetting('locale', v.first);
            },
          ),
        ),
        SwitchListTile(
          title: Text(s.t('theme')),
          value: dark,
          onChanged: (v) async {
            ref.read(themeModeProvider.notifier).state =
                v ? ThemeMode.dark : ThemeMode.light;
            await repo.setSetting('dark', v ? '1' : '0');
          },
        ),
        ListTile(
          title: Text(s.t('dailyGoal')),
          trailing: Text(digitsOf('$goal', fa: s.isFa)),
          onTap: () async {
            final r = await formDialog(context, s.t('dailyGoal'), [
              (key: 'goal', label: s.t('dailyGoal'), number: true),
            ], initial: {
              'goal': '$goal'
            });
            if (r == null) {
              return;
            }
            final v = double.tryParse(r['goal']!.trim())?.round();
            if (v == null || v < 0) {
              return;
            }
            ref.read(dailyGoalProvider.notifier).state = v;
            await repo.setSetting('dailyGoal', '$v');
          },
        ),
        const Divider(),
        ListTile(
          leading: const Icon(Icons.upload_outlined),
          title: Text(s.t('export')),
          onTap: () async {
            final text = await repo.exportJson();
            await Clipboard.setData(ClipboardData(text: text));
            toast(s.t('copied'));
          },
        ),
        ListTile(
          leading: const Icon(Icons.download_outlined),
          title: Text(s.t('import')),
          onTap: () async {
            String msg;
            try {
              final clip = await Clipboard.getData(Clipboard.kTextPlain);
              await repo.importJson(clip?.text ?? '');
              msg = s.t('imported');
            } on FormatException {
              msg = s.t('importError');
            }
            toast(msg);
          },
        ),
      ]),
    );
  }
}
