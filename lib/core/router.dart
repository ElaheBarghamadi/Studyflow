import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../features/analytics/analytics_page.dart';
import '../features/balance/balance_page.dart';
import '../features/calendar/calendar_page.dart';
import '../features/dashboard/dashboard_page.dart';
import '../features/exams/exams_page.dart';
import '../features/log/log_page.dart';
import '../features/notes/notes_page.dart';
import '../features/planner/planner_page.dart';
import '../features/timer/active_timer_pill.dart';
import '../features/timer/timer_controller.dart';
import '../features/timer/timer_notifications.dart';
import '../features/settings/settings_page.dart';
import '../features/subjects/subjects_page.dart';
import '../features/timer/timer_page.dart';
import 'design.dart';
import 'reminders.dart';
import 'strings.dart';

typedef _Tab = (String, String, IconData, Widget);
const List<_Tab> _tabs = [
  ('dashboard', '/', Icons.home_outlined, DashboardPage()),
  ('calendar', '/calendar', Icons.calendar_month_outlined, CalendarPage()),
  ('log', '/log', Icons.edit_note, LogPage()),
  ('timer', '/timer', Icons.timer_outlined, TimerPage()),
  ('planner', '/planner', Icons.event_note_outlined, PlannerPage()),
  ('analytics', '/analytics', Icons.bar_chart_outlined, AnalyticsPage()),
  ('balance', '/balance', Icons.donut_large_outlined, BalancePage()),
  ('subjects', '/subjects', Icons.menu_book_outlined, SubjectsPage()),
  ('exams', '/exams', Icons.quiz_outlined, ExamsPage()),
  ('notes', '/notes', Icons.sticky_note_2_outlined, NotesPage()),
  ('settings', '/settings', Icons.settings_outlined, SettingsPage()),
];

/// Destinations shown in the phone bottom bar, in order.
/// Must list every tab, in the same order as [_tabs]: the bar indexes into
/// both lists and the active item is derived from the tab index.
const _destinations = [
  ('dashboard', Icons.home_outlined, Icons.home),
  ('calendar', Icons.calendar_month_outlined, Icons.calendar_month),
  ('log', Icons.edit_note, Icons.edit_note),
  ('timer', Icons.timer_outlined, Icons.timer),
  ('planner', Icons.event_note_outlined, Icons.event_note),
  ('analytics', Icons.bar_chart_outlined, Icons.bar_chart),
  ('balance', Icons.donut_large_outlined, Icons.donut_large),
  ('subjects', Icons.menu_book_outlined, Icons.menu_book),
  ('exams', Icons.quiz_outlined, Icons.quiz),
  ('notes', Icons.sticky_note_2_outlined, Icons.sticky_note_2),
  ('settings', Icons.settings_outlined, Icons.settings),
];

final routerProvider = Provider<GoRouter>((ref) {
  final router = GoRouter(
    routes: [
      ShellRoute(
        builder: (c, state, child) => AppShell(
          key: ValueKey(Localizations.localeOf(c).languageCode),
          location: state.uri.path,
          child: child,
        ),
        routes: [
          for (final t in _tabs)
            GoRoute(
              path: t.$2,
              // A short fade + tiny lift instead of a hard cut. Switching tabs
              // used to feel like a page reload; 180ms of cross-fade makes the
              // same screen feel like one continuous app.
              pageBuilder: (c, s) => CustomTransitionPage(
                key: ValueKey(t.$2),
                transitionDuration: const Duration(milliseconds: 180),
                reverseTransitionDuration: const Duration(milliseconds: 140),
                child: t.$4,
                transitionsBuilder: (c, animation, secondary, child) {
                  final curved = CurvedAnimation(
                    parent: animation,
                    curve: Curves.easeOutCubic,
                    reverseCurve: Curves.easeInCubic,
                  );
                  return FadeTransition(
                    opacity: curved,
                    child: SlideTransition(
                      position: Tween<Offset>(
                        begin: const Offset(0, 0.02),
                        end: Offset.zero,
                      ).animate(curved),
                      child: child,
                    ),
                  );
                },
              ),
            ),
        ],
      ),
    ],
  );
  ref.onDispose(router.dispose);
  return router;
});

class AppShell extends ConsumerWidget {
  const AppShell({super.key, required this.location, required this.child});
  final String location;
  final Widget child;

  int get _index {
    final exact = _tabs.indexWhere((t) => t.$2 == location);
    if (exact >= 0) return exact;
    final nested = _tabs.indexWhere(
      (t) => t.$2 != '/' && location.startsWith('${t.$2}/'),
    );
    return nested < 0 ? 0 : nested;
  }

  void _go(BuildContext context, String path) => context.go(path);

  /// Shows the running timer as a compact strip above the page, on every tab
  /// except the timer's own (where the hero card carries the clock).
  Widget _activeTimerStrip(Widget child, bool show) {
    if (!show) return child;
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 10, 14, 0),
          child: Align(alignment: Alignment.centerRight, child: ActiveTimerPill()),
        ),
        Expanded(child: child),
      ],
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = S.of(context);
    final wide = MediaQuery.sizeOf(context).width >= 900;
    // Keeps the scheduled reminders in step with the plan (cheap, idempotent).
    ref.watch(remindersSyncProvider);
    // Keeps the ongoing lock-screen timer notification in step with the timer.
    ref.watch(activeTimerNotificationProvider);

    // The timer page carries its own clock; the strip would only duplicate it.
    final timerState = ref.watch(timerProvider);
    final showStrip =
        !timerState.isIdle && !location.startsWith('/timer');

    if (wide) {
      return Scaffold(
        body: Row(
          children: [
            _SideRail(index: _index, onSelect: (p) => _go(context, p), s: s),
            Expanded(child: _activeTimerStrip(child, showStrip)),
          ],
        ),
      );
    }

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: _activeTimerStrip(child, showStrip),
      ),
      bottomNavigationBar: _BottomBar(
        index: _index,
        onSelect: (p) => _go(context, p),
        s: s,
      ),
    );
  }
}

/// Phone navigation: a floating cream dock, a lime pill for the active tab.
///
/// Nine destinations do not fit on a phone, so the dock scrolls horizontally
/// and always brings the active tab fully into view (it is rebuilt when the
/// location changes, and the resulting scroll is animated after the first
/// frame). The active tab is a lime sticker with a hard ink shadow; everything
/// else is plain ink on the card, so the bar reads as paper rather than as a
/// heavy black slab.
class _BottomBar extends StatefulWidget {
  const _BottomBar({
    required this.index,
    required this.onSelect,
    required this.s,
  });

  final int index;
  final void Function(String) onSelect;
  final S s;

  @override
  State<_BottomBar> createState() => _BottomBarState();
}

class _BottomBarState extends State<_BottomBar> {
  static const double _itemWidth = 74;
  static const double _pad = 8;

  final _controller = ScrollController();

  @override
  void initState() {
    super.initState();
    // The controller has no viewport until the first layout has happened.
    WidgetsBinding.instance.addPostFrameCallback((_) => _revealActive());
  }

  @override
  void didUpdateWidget(covariant _BottomBar old) {
    super.didUpdateWidget(old);
    if (old.index != widget.index) _revealActive();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  /// Scrolls just enough to show the active tab, with its neighbours if the
  /// viewport allows it. No-op before the first layout or when it already fits.
  void _revealActive() {
    if (!_controller.hasClients) return;
    final pos = _controller.position;
    final key = _destinations[widget.index].$1;
    final i = _destinations.indexWhere((d) => d.$1 == key);
    if (i < 0) return;
    final start = _pad + i * _itemWidth;
    final end = start + _itemWidth;
    final view = pos.viewportDimension;
    var target = pos.pixels;
    if (start < target) {
      target = start;
    } else if (end > target + view) {
      target = end - view;
    }
    target = target.clamp(pos.minScrollExtent, pos.maxScrollExtent);
    if ((target - pos.pixels).abs() < 0.5) return;
    _controller.animateTo(
      target,
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOut,
    );
  }

  @override
  Widget build(BuildContext context) {
    final activeKey = _tabs[widget.index].$1;

    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
        child: _GlassSurface(
          radius: N.radius + 4,
          child: Padding(
            padding: const EdgeInsets.all(_pad),
            child: SingleChildScrollView(
              controller: _controller,
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  for (final d in _destinations)
                    SizedBox(
                      width: _itemWidth,
                      child: _NavItem(
                        label: widget.s.t(d.$1),
                        icon: activeKey == d.$1 ? d.$3 : d.$2,
                        active: activeKey == d.$1,
                        onTap: () => widget.onSelect(
                          _tabs.firstWhere((t) => t.$1 == d.$1).$2,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Neutral container that turns into a frosted pane in the glass styles and
/// stays a plain cream card in the classic theme.
class _GlassSurface extends StatelessWidget {
  const _GlassSurface({required this.child, this.radius = 0});
  final Widget child;
  final double radius;

  @override
  Widget build(BuildContext context) {
    if (!N.isGlass) {
      return Container(
        decoration: BoxDecoration(
          color: N.cream,
          borderRadius: BorderRadius.circular(radius),
          border: Border.all(color: N.borderColor, width: N.border),
          boxShadow: N.shadow(const Offset(0, 4)),
        ),
        child: child,
      );
    }
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        boxShadow: N.shadow(const Offset(0, 2)),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(radius),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: N.cream.withValues(alpha: 0.82),
              borderRadius: BorderRadius.circular(radius),
              border: Border.all(color: N.borderColor, width: N.border),
            ),
            child: child,
          ),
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
    final ink = active ? N.onAccent : N.ink;
    final selected = active ? 1.0 : 0.0;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 260),
        curve: Curves.easeOutCubic,
        padding: const EdgeInsets.symmetric(vertical: 7, horizontal: 4),
        decoration: BoxDecoration(
          color: active ? N.lime : Colors.transparent,
          borderRadius: BorderRadius.circular(N.radiusSmall),
          border: Border.all(
            color: active ? N.ink : Colors.transparent,
            width: 2,
          ),
          boxShadow: active ? N.shadow(const Offset(2, 2)) : null,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TweenAnimationBuilder<double>(
              tween: Tween(begin: 0.86, end: 1 - selected * 0.14),
              duration: const Duration(milliseconds: 260),
              curve: Curves.easeOutBack,
              builder: (_, scale, child) =>
                  Transform.scale(scale: scale, child: child),
              child: Icon(icon, size: 21, color: ink),
            ),
            const SizedBox(height: 3),
            AnimatedDefaultTextStyle(
              duration: const Duration(milliseconds: 260),
              style: N.label.copyWith(
                fontSize: 10.5,
                color: ink,
                fontWeight: active ? FontWeight.w900 : FontWeight.w800,
              ),
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Wide-window navigation rail.
class _SideRail extends StatelessWidget {
  const _SideRail({
    required this.index,
    required this.onSelect,
    required this.s,
  });
  final int index;
  final void Function(String) onSelect;
  final S s;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 252,
      decoration: BoxDecoration(
        color: N.cream,
        border: Border(
          right: BorderSide(color: N.borderColor, width: N.border),
        ),
      ),
      child: SafeArea(
        right: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 20, 16, 20),
          children: [
            Padding(
              padding: const EdgeInsets.only(bottom: 22, left: 4),
              child: Text('StudyFlow', style: N.hero.copyWith(fontSize: 26)),
            ),
            for (var i = 0; i < _tabs.length; i++)
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: GestureDetector(
                  onTap: () => onSelect(_tabs[i].$2),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 11,
                    ),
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
                    child: Row(
                      children: [
                        Icon(
                          _tabs[i].$3,
                          size: 20,
                          color: i == index ? N.onAccent : N.ink,
                        ),
                        const SizedBox(width: 12),
                        // A long label in English must shorten, never push the
                        // rail item past its own border.
                        Expanded(
                          child: Text(
                            s.t(_tabs[i].$1),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: N.title.copyWith(
                              fontSize: 15,
                              color: i == index ? N.onAccent : N.ink,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
