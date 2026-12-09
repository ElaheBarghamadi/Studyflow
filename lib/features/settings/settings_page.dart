import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/design.dart';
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

    Widget row({
      required IconData icon,
      required String title,
      required Widget trailing,
      VoidCallback? onTap,
      Color color = N.white,
    }) =>
        Padding(
          padding: const EdgeInsets.only(bottom: 14),
          child: NBox(
            color: color,
            padding: const EdgeInsets.fromLTRB(14, 6, 6, 6),
            onTap: onTap,
            child: Row(children: [
              Container(
                width: 34,
                height: 34,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: N.lime,
                  borderRadius: BorderRadius.circular(9),
                  border: Border.all(color: N.ink, width: 2.5),
                ),
                child: Icon(icon, size: 18, color: N.ink),
              ),
              const SizedBox(width: 12),
              Expanded(
                  child: Text(title, style: N.title.copyWith(fontSize: 15))),
              trailing,
            ]),
          ),
        );

    Widget segment(String label, bool active, VoidCallback onTap) =>
        GestureDetector(
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
            margin: const EdgeInsets.symmetric(horizontal: 2),
            decoration: BoxDecoration(
              color: active ? N.ink : N.white,
              borderRadius: BorderRadius.circular(9),
              border: Border.all(color: N.ink, width: 2.5),
            ),
            child: Text(
              label,
              style: N.label.copyWith(
                fontSize: 12,
                color: active ? N.lime : N.ink,
              ),
            ),
          ),
        );

    return Scaffold(
      appBar: AppBar(title: Text(s.t('settings'))),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(18, 8, 18, 28),
        children: [
          row(
            icon: Icons.translate,
            title: s.t('language'),
            trailing: Row(mainAxisSize: MainAxisSize.min, children: [
              segment('فارسی', locale.languageCode == 'fa', () {
                if (locale.languageCode == 'fa') return;
                ref.read(localeProvider.notifier).state = const Locale('fa');
                repo.setSetting('locale', 'fa');
              }),
              segment('English', locale.languageCode == 'en', () {
                if (locale.languageCode == 'en') return;
                ref.read(localeProvider.notifier).state = const Locale('en');
                repo.setSetting('locale', 'en');
              }),
            ]),
          ),
          // The new look is a single, cohesive light theme (the dark switch is
          // kept so existing saved preferences keep working).
          const SizedBox.shrink(),
          row(
            icon: Icons.dark_mode_outlined,
            title: s.t('theme'),
            trailing: Switch(
              value: dark,
              onChanged: (v) {
                ref.read(themeModeProvider.notifier).state =
                    v ? ThemeMode.dark : ThemeMode.light;
                repo.setSetting('dark', v ? '1' : '0');
              },
            ),
          ),
          row(
            icon: Icons.flag_outlined,
            title: s.t('dailyGoal'),
            color: N.lime,
            trailing: Padding(
              padding: const EdgeInsetsDirectional.only(end: 8),
              child: Text(digitsOf('$goal', fa: s.isFa),
                  style: N.hero.copyWith(fontSize: 20)),
            ),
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
          const SizedBox(height: 6),
          NSectionTitle(s.t('backup')),
          const SizedBox(height: 12),
          Padding(
            padding: const EdgeInsets.only(bottom: 14),
            child: NButton(
              label: s.t('export'),
              icon: Icons.upload_outlined,
              expanded: true,
              color: N.white,
              onPressed: () async {
                final text = await repo.exportJson();
                await Clipboard.setData(ClipboardData(text: text));
                toast(s.t('copied'));
              },
            ),
          ),
          NButton(
            label: s.t('import'),
            icon: Icons.download_outlined,
            expanded: true,
            color: N.pink,
            onPressed: () async {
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
          const SizedBox(height: 28),
          Center(
            child: Text(
              'StudyFlow · v0.1.0',
              style: N.label
                  .copyWith(fontSize: 11, color: N.ink.withValues(alpha: 0.5)),
            ),
          ),
        ],
      ),
    );
  }
}
