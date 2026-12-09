import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../features/analytics/analytics_page.dart';
import '../features/dashboard/dashboard_page.dart';
import '../features/exams/exams_page.dart';
import '../features/notes/notes_page.dart';
import '../features/planner/planner_page.dart';
import '../features/settings/settings_page.dart';
import '../features/subjects/subjects_page.dart';
import '../features/timer/timer_page.dart';
import 'design.dart';
import 'strings.dart';

typedef _Tab = (String, String, IconData, Widget);
const List<_Tab> _tabs = [
  ('dashboard', '/', Icons.home_outlined, DashboardPage()),
  ('timer', '/timer', Icons.timer_outlined, TimerPage()),
  ('planner', '/planner', Icons.event_note_outlined, PlannerPage()),
  ('analytics', '/analytics', Icons.bar_chart_outlined, AnalyticsPage()),
  ('subjects', '/subjects', Icons.menu_book_outlined, SubjectsPage()),
  ('exams', '/exams', Icons.quiz_outlined, ExamsPage()),
  ('notes', '/notes', Icons.sticky_note_2_outlined, NotesPage()),
  ('settings', '/settings', Icons.settings_outlined, SettingsPage()),
];

const _destinations = [
  ('dashboard', Icons.home_outlined, Icons.home),
  ('timer', Icons.timer_outlined, Icons.timer),
  ('planner', Icons.event_note_outlined, Icons.event_note),
  ('analytics', Icons.bar_chart_outlined, Icons.bar_chart),
];

final routerProvider = Provider<GoRouter>((ref) {
  final router = GoRouter(routes: [
    ShellRoute(
      builder: (c, state, child) => AppShell(
        key: ValueKey(Localizations.localeOf(c).languageCode),
        location: state.uri.path,
        child: child,
      ),
      routes: [
        for (final t in _tabs)
          GoRoute(
              path: t.$2, pageBuilder: (c, s) => NoTransitionPage(child: t.$4)),
      ],
    ),
  ]);
  ref.onDispose(router.dispose);
  return router;
});

class AppShell extends StatelessWidget {
  const AppShell({super.key, required this.location, required this.child});
  final String location;
  final Widget child;

  int get _index {
    final exact = _tabs.indexWhere((t) => t.$2 == location);
    if (exact >= 0) return exact;
    final nested =
        _tabs.indexWhere((t) => t.$2 != '/' && location.startsWith('${t.$2}/'));
    return nested < 0 ? 0 : nested;
  }

  void _go(BuildContext context, String path) => context.go(path);

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final wide = MediaQuery.sizeOf(context).width >= 900;

    if (wide) {
      return Scaffold(
        body: Row(children: [
          _SideRail(index: _index, onSelect: (p) => _go(context, p), s: s),
          Expanded(child: child),
        ]),
      );
    }

    return Scaffold(
      body: SafeArea(bottom: false, child: child),
      bottomNavigationBar: _BottomBar(
        index: _index,
        onSelect: (p) => _go(context, p),
        s: s,
      ),
    );
  }
}

/// Phone navigation: a floating black bar with sticker-ish active tab.
class _BottomBar extends StatelessWidget {
  const _BottomBar(
      {required this.index, required this.onSelect, required this.s});
  final int index;
  final void Function(String) onSelect;
  final S s;

  @override
  Widget build(BuildContext context) {
    // The bottom bar shows the four main destinations; subjects/notes/settings
    // are reachable from the "more" sheet.
    final active = _destinations.indexWhere((d) {
      final tab = _tabs[index];
      return d.$1 == tab.$1;
    });

    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
        child: Container(
          decoration: BoxDecoration(
            color: N.ink,
            borderRadius: BorderRadius.circular(N.radius),
            border: Border.all(color: N.ink, width: N.border),
            boxShadow:
                N.shadow(const Offset(0, 5), N.ink.withValues(alpha: 0.25)),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
          child: Row(children: [
            for (var i = 0; i < _destinations.length; i++)
              Expanded(
                child: _NavItem(
                  label: s.t(_destinations[i].$1),
                  icon: active == i ? _destinations[i].$3 : _destinations[i].$2,
                  active: active == i,
                  onTap: () => onSelect(
                      _tabs.firstWhere((t) => t.$1 == _destinations[i].$1).$2),
                ),
              ),
            Expanded(
              child: _NavItem(
                label: s.t('settings'),
                icon: active < 0 ? Icons.settings : Icons.settings_outlined,
                active: active < 0 && _tabs[index].$1 == 'settings',
                onTap: () => onSelect('/settings'),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  const _NavItem({
    required this.label,
    required this.icon,
    required this.active,
    required this.onTap,
  });
  final String label;
  final IconData icon;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        curve: Curves.easeOut,
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
        decoration: BoxDecoration(
          color: active ? N.lime : Colors.transparent,
          borderRadius: BorderRadius.circular(N.radiusSmall),
        ),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, size: 22, color: active ? N.ink : N.cream),
          const SizedBox(height: 3),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: N.label.copyWith(
              fontSize: 10.5,
              color: active ? N.ink : N.cream,
            ),
          ),
        ]),
      ),
    );
  }
}

/// Wide-window navigation rail.
class _SideRail extends StatelessWidget {
  const _SideRail(
      {required this.index, required this.onSelect, required this.s});
  final int index;
  final void Function(String) onSelect;
  final S s;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 248,
      decoration: const BoxDecoration(
        color: N.paper,
        border: Border(right: BorderSide(color: N.ink, width: N.border)),
      ),
      child: SafeArea(
        right: false,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Padding(
              padding: const EdgeInsets.only(bottom: 18, left: 4),
              child: Text('StudyFlow', style: N.hero.copyWith(fontSize: 26)),
            ),
            for (var i = 0; i < _tabs.length; i++)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: GestureDetector(
                  onTap: () => onSelect(_tabs[i].$2),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 12, vertical: 11),
                    decoration: BoxDecoration(
                      color: i == index ? N.lime : Colors.transparent,
                      borderRadius: BorderRadius.circular(N.radiusSmall),
                      border: Border.all(
                        color: i == index ? N.ink : Colors.transparent,
                        width: N.border,
                      ),
                      boxShadow:
                          i == index ? N.shadow(const Offset(3, 3)) : null,
                    ),
                    child: Row(children: [
                      Icon(_tabs[i].$3, size: 20, color: N.ink),
                      const SizedBox(width: 12),
                      Text(
                        s.t(_tabs[i].$1),
                        style: N.title.copyWith(fontSize: 15),
                      ),
                    ]),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
