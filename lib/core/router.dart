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
import 'strings.dart';

typedef _Tab = (String, String, IconData, Widget);
const List<_Tab> _tabs = [
  ('dashboard', '/', Icons.dashboard_outlined, DashboardPage()),
  ('subjects', '/subjects', Icons.menu_book_outlined, SubjectsPage()),
  ('timer', '/timer', Icons.timer_outlined, TimerPage()),
  ('planner', '/planner', Icons.event_note_outlined, PlannerPage()),
  ('exams', '/exams', Icons.quiz_outlined, ExamsPage()),
  ('analytics', '/analytics', Icons.bar_chart_outlined, AnalyticsPage()),
  ('notes', '/notes', Icons.sticky_note_2_outlined, NotesPage()),
  ('settings', '/settings', Icons.settings_outlined, SettingsPage()),
];

final routerProvider = Provider<GoRouter>((ref) {
  final router = GoRouter(routes: [
    ShellRoute(
      // Flutter reuses the shell page across navigations, so localised copy has
      // to rebuild when the language changes.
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

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    // Most specific match first: '/' must not swallow every other route.
    final idx = () {
      final exact = _tabs.indexWhere((t) => t.$2 == location);
      if (exact >= 0) return exact;
      final nested = _tabs
          .indexWhere((t) => t.$2 != '/' && location.startsWith('${t.$2}/'));
      return nested < 0 ? 0 : nested;
    }();
    void go(int i) => context.go(_tabs[i].$2);

    if (MediaQuery.sizeOf(context).width >= 800) {
      return Scaffold(
        body: Row(children: [
          NavigationRail(
            extended: true,
            selectedIndex: idx,
            onDestinationSelected: go,
            destinations: [
              for (final t in _tabs)
                NavigationRailDestination(
                    icon: Icon(t.$3), label: Text(s.t(t.$1))),
            ],
          ),
          const VerticalDivider(width: 1),
          Expanded(child: child),
        ]),
      );
    }
    return Scaffold(
      body: child,
      bottomNavigationBar: NavigationBar(
        selectedIndex: idx,
        onDestinationSelected: go,
        // Eight destinations do not fit next to their labels on a phone, so
        // only the selected one shows its label.
        labelBehavior: NavigationDestinationLabelBehavior.onlyShowSelected,
        destinations: [
          for (final t in _tabs)
            NavigationDestination(icon: Icon(t.$3), label: s.t(t.$1)),
        ],
      ),
    );
  }
}
