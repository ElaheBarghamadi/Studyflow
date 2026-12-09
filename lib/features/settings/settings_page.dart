import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/design.dart';
import '../../core/format.dart';
import '../../core/notifier.dart';
import '../../core/providers.dart';
import '../../core/strings.dart';
import '../../core/toast.dart';
import '../../core/widgets.dart';

class SettingsPage extends ConsumerWidget {
  const SettingsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = S.of(context);
    final repo = ref.read(repoProvider);
    final locale = ref.watch(localeProvider);
    final goal = ref.watch(dailyGoalProvider);
    final monthGoal = ref.watch(monthlyGoalProvider);
    final themeMode = ref.watch(themeModeProvider);
    final notifOn = ref.watch(notificationsEnabledProvider);

    void toast(String msg) => showToast(context, msg);

    Widget group({required String title, required List<Widget> children}) =>
        Padding(
          padding: const EdgeInsets.only(bottom: N.gapL),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              NSectionTitle(title),
              const SizedBox(height: 12),
              for (var i = 0; i < children.length; i++) ...[
                if (i > 0) const SizedBox(height: 12),
                children[i],
              ],
            ],
          ),
        );

    Widget row({
      required IconData icon,
      required String title,
      required Widget trailing,
      VoidCallback? onTap,
      Color? color,
    }) => NBox(
      color: color,
      padding: const EdgeInsets.fromLTRB(16, 10, 10, 10),
      onTap: onTap,
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: N.lime,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: N.ink, width: 2.5),
            ),
            child: Icon(icon, size: 19, color: N.onAccent),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Text(title, style: N.title.copyWith(fontSize: 15)),
            ),
          ),
          const SizedBox(width: 8),
          trailing,
        ],
      ),
    );

    Widget stackedRow({
      required IconData icon,
      required String title,
      required List<Widget> options,
    }) =>
        NBox(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(children: [
                Container(
                  width: 34,
                  height: 34,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: N.lime,
                    borderRadius: BorderRadius.circular(9),
                    border: Border.all(color: N.ink, width: 2.5),
                  ),
                  child: Icon(icon, size: 18, color: N.onAccent),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(title, style: N.title.copyWith(fontSize: 15)),
                ),
              ]),
              const SizedBox(height: 12),
              Wrap(spacing: 6, runSpacing: 8, children: options),
            ],
          ),
        );

    Widget segment(String label, bool active, VoidCallback onTap) =>
        GestureDetector(
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            margin: const EdgeInsets.symmetric(horizontal: 2),
            decoration: BoxDecoration(
              color: active ? N.lime : N.white,
              borderRadius: BorderRadius.circular(9),
              border: Border.all(color: N.ink, width: 2.5),
              boxShadow: active ? N.shadow(const Offset(2, 2)) : null,
            ),
            child: Text(
              label,
              style: N.label.copyWith(fontSize: 12, color: N.onAccent),
            ),
          ),
        );

    Future<void> setTheme(ThemeMode m) async {
      ref.read(themeModeProvider.notifier).state = m;
      await repo.setSetting('themeMode', m.name);
    }

    Future<void> toggleNotifications(bool on) async {
      ref.read(notificationsEnabledProvider.notifier).state = on;
      NotifierService.instance.enabled = on;
      await repo.setSetting('notifications', on ? '1' : '0');
      if (on) {
        final ok = await NotifierService.instance.ensurePermission();
        if (!context.mounted) return;
        toast(ok ? s.t('notifOn') : s.t('notifDenied'));
      }
    }

    Widget goalRow({
      required String title,
      required int value,
      required Color color,
      required Future<void> Function(int) onSaved,
    }) => row(
      icon: Icons.flag_outlined,
      title: title,
      color: color,
      trailing: Padding(
        padding: const EdgeInsetsDirectional.only(end: 8),
        child: Text(
          digitsOf('$value', fa: s.isFa),
          style: N.hero.copyWith(fontSize: 20),
        ),
      ),
      onTap: () async {
        final r = await formDialog(
          context,
          title,
          [(key: 'goal', label: title, number: true)],
          initial: {'goal': '$value'},
        );
        if (r == null) return;
        final v = double.tryParse(r['goal']!.trim())?.round();
        if (v == null || v < 0) return;
        await onSaved(v);
      },
    );

    return Scaffold(
      body: Column(
        children: [
          NPageHeader(title: s.t('settings')),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(
                N.pagePad,
                10,
                N.pagePad,
                N.listBottom,
              ),
              children: [
                // ---- appearance ----
                group(
                  title: s.t('appearance'),
                  children: [
                    row(
                      icon: Icons.dark_mode_outlined,
                      title: s.t('theme'),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          segment(
                            s.t('themeLight'),
                            themeMode == ThemeMode.light,
                            () => setTheme(ThemeMode.light),
                          ),
                          segment(
                            s.t('themeDark'),
                            themeMode == ThemeMode.dark,
                            () => setTheme(ThemeMode.dark),
                          ),
                          segment(
                            s.t('themeSystem'),
                            themeMode == ThemeMode.system,
                            () => setTheme(ThemeMode.system),
                          ),
                        ],
                      ),
                    ),
                    row(
                      icon: Icons.translate,
                      title: s.t('language'),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          segment('فارسی', locale.languageCode == 'fa', () {
                            if (locale.languageCode == 'fa') return;
                            ref.read(localeProvider.notifier).state =
                                const Locale('fa');
                            repo.setSetting('locale', 'fa');
                          }),
                          segment('EN', locale.languageCode == 'en', () {
                            if (locale.languageCode == 'en') return;
                            ref.read(localeProvider.notifier).state =
                                const Locale('en');
                            repo.setSetting('locale', 'en');
                          }),
                        ],
                      ),
                    ),
                  ],
                ),

                // ---- reminders ----
                NotifPermissionCard(
                  title: s.t('notifications'),
                  body: notifOn
                      ? s.t('notificationsBody')
                      : s.t('notificationsOff'),
                  enabled: notifOn,
                  onChanged: toggleNotifications,
                  buttonLabel: s.t('allowNotifications'),
                  onAsk: () async {
                    final ok = await NotifierService.instance
                        .ensurePermission();
                    if (!context.mounted) return;
                    toast(ok ? s.t('notifOn') : s.t('notifDenied'));
                  },
                ),
                const SizedBox(height: N.gapL),

                // ---- goals ----
                group(
                  title: s.t('goal'),
                  children: [
                    goalRow(
                      title: s.t('dailyGoal'),
                      value: goal,
                      color: N.lime,
                      onSaved: (v) async {
                        ref.read(dailyGoalProvider.notifier).state = v;
                        await repo.setSetting('dailyGoal', '$v');
                      },
                    ),
                    goalRow(
                      title: s.t('monthlyGoal'),
                      value: monthGoal,
                      color: N.pink,
                      onSaved: (v) async {
                        ref.read(monthlyGoalProvider.notifier).state = v;
                        await repo.setSetting('monthlyGoal', '$v');
                      },
                    ),
                  ],
                ),

                // ---- backup ----
                group(
                  title: s.t('backup'),
                  children: [
                    NButton(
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
                    NButton(
                      label: s.t('import'),
                      icon: Icons.download_outlined,
                      expanded: true,
                      color: N.pink,
                      onPressed: () async {
                        String msg;
                        try {
                          final clip = await Clipboard.getData(
                            Clipboard.kTextPlain,
                          );
                          await repo.importJson(clip?.text ?? '');
                          msg = s.t('imported');
                        } on FormatException {
                          msg = s.t('importError');
                        }
                        toast(msg);
                      },
                    ),
                  ],
                ),
                Center(
                  child: Text(
                    'StudyFlow · v0.1.0',
                    style: N.label.copyWith(fontSize: 11, color: N.muted),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
