import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/backup.dart';
import '../../core/design.dart';
import '../../core/format.dart';
import '../../core/notifier.dart';
import '../../core/providers.dart';
import '../../core/strings.dart';
import '../../core/toast.dart';
import '../../core/widgets.dart';

class SettingsPage extends ConsumerStatefulWidget {
  const SettingsPage({super.key});

  @override
  ConsumerState<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends ConsumerState<SettingsPage>
    with WidgetsBindingObserver {
  /// null until the OS has been asked; then exactly what it said.
  bool? granted;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // Ask the OS straight away (Android 13+ only shows this dialog in
    // response to a request; nothing happens while the user has to find a
    // button first).
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!ref.read(notificationsEnabledProvider)) return;
      final ok = await NotifierService.instance.ensurePermission();
      if (!mounted) return;
      setState(() => granted = ok);
    });
    _refresh();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  /// Coming back from the system settings must update the status line.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _refresh();
  }

  Future<void> _refresh() async {
    final ok = await NotifierService.instance.refreshStatus();
    if (!mounted) return;
    setState(() => granted = ok);
  }

  void onPermissionChanged(bool ok) => setState(() => granted = ok);

  @override
  Widget build(BuildContext context) {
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
    }) =>
        NBox(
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
      if (!on) {
        await NotifierService.instance.cancelAll();
        return;
      }
      final ok = await NotifierService.instance.ensurePermission(force: true);
      if (!context.mounted) return;
      onPermissionChanged(ok);
      toast(ok ? s.t('notifGranted') : s.t('notifBlocked'));
      if (!ok) await NotifierService.instance.openSystemSettings();
    }

    /// Creates the backup file, says where it is, and offers to share it (the
    /// only reliable way to get it off a phone).
    Future<void> backup() async {
      // Attachments travel inside the JSON as base64: one file really is the
      // whole library, pictures included.
      final json = await repo.exportJson();
      final file = await writeBackup(json, repo.exportFileName);
      if (!context.mounted) return;
      toast(s.t('backupSaved'));
      await shareBackup(file, subject: 'StudyFlow backup');
    }

    /// Picks a file, shows what is inside, asks merge vs. replace, restores.
    Future<void> restore() async {
      final picked = await pickBackupFile();
      if (!context.mounted) return;
      if (picked == null) {
        toast(s.t('restorePickCancelled'));
        return;
      }
      final counts = await repo.inspectJson(picked.text);
      if (!context.mounted) return;
      if (counts == null) {
        toast(s.t('importError'));
        return;
      }
      final summary = counts.entries
          .where((e) => e.value > 0)
          .map((e) => '${s.t(e.key)}: ${digitsOf('${e.value}', fa: s.isFa)}')
          .join(' · ');
      final replace = await confirm(
        context,
        title: s.t('restoreMode'),
        message: '${s.t('restoreSummary')} $summary\n\n'
            '${s.t('restoreReplaceHint')}',
        okLabel: s.t('restoreReplace'),
      );
      if (!context.mounted) return;
      try {
        await repo.importJson(picked.text, merge: !replace);
        if (!context.mounted) return;
        toast(s.t(replace ? 'restoredReplaced' : 'restoredMerged'));
      } on FormatException {
        if (!context.mounted) return;
        toast(s.t('importError'));
      }
    }

    Widget goalRow({
      required String title,
      required int value,
      required Color color,
      required Future<void> Function(int) onSaved,
    }) =>
        row(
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
                    stackedRow(
                      icon: Icons.dark_mode_outlined,
                      title: s.t('theme'),
                      options: [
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
                    stackedRow(
                      icon: Icons.translate,
                      title: s.t('language'),
                      options: [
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
                  ],
                ),

                // ---- reminders ----
                group(
                  title: s.t('notifications'),
                  children: [
                    NBox(
                      color: notifOn ? N.lime : N.cream,
                      padding: const EdgeInsets.fromLTRB(16, 14, 10, 14),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  s.t('notifications'),
                                  style: N.title.copyWith(fontSize: 15),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  notifOn
                                      ? s.t('notificationsBody')
                                      : s.t('notificationsOff'),
                                  style: N.body.copyWith(
                                    fontSize: 12,
                                    color: N.ink.withValues(alpha: 0.75),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Switch(
                            value: notifOn,
                            onChanged: toggleNotifications,
                          ),
                        ],
                      ),
                    ),
                    // What the OS reports, not what we hope.
                    NBox(
                      color: N.white,
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Icon(
                                granted == true
                                    ? Icons.notifications_active
                                    : Icons.notifications_off,
                                size: 18,
                                color: granted == true ? N.ink : N.danger,
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  granted == null
                                      ? s.t('notifUnknown')
                                      : granted!
                                          ? s.t('notifGranted')
                                          : s.t('notifBlocked'),
                                  style: N.body.copyWith(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              NButton(
                                label: s.t('openSystemSettings'),
                                icon: Icons.settings_outlined,
                                small: true,
                                color: N.white,
                                onPressed: () async {
                                  await NotifierService.instance
                                      .openSystemSettings();
                                },
                              ),
                              NButton(
                                label: s.t('testNotif'),
                                icon: Icons.notifications_none,
                                small: true,
                                color: N.pink,
                                onPressed: () async {
                                  final ok = await NotifierService.instance
                                      .ensurePermission(force: true);
                                  await NotifierService.instance.testReminder();
                                  if (!context.mounted) return;
                                  onPermissionChanged(ok);
                                  toast(ok
                                      ? s.t('testNotifSent')
                                      : s.t('notifBlocked'));
                                },
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),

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
                    Text(
                      s.t('backupHint'),
                      style: N.body.copyWith(
                        fontSize: 12.5,
                        color: N.muted,
                      ),
                    ),
                    NButton(
                      label: s.t('backupToFile'),
                      icon: Icons.save_alt,
                      expanded: true,
                      color: N.lime,
                      onPressed: backup,
                    ),
                    NButton(
                      label: s.t('restoreFromFile'),
                      icon: Icons.folder_open,
                      expanded: true,
                      color: N.pink,
                      onPressed: restore,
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
