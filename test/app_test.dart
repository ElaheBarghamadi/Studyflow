import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:studyflow/core/providers.dart';
import 'package:studyflow/core/format.dart';
import 'package:studyflow/core/jalali.dart';
import 'package:studyflow/core/widgets.dart';
import 'package:studyflow/core/strings.dart';

import 'helpers.dart';

const _fa = Locale('fa');
String t(String key) => S(_fa).t(key);

/// Taps a destination in the side rail. The rail scrolls, so a label can be
/// built but off stage; `ensureVisible` scrolls it in before the tap.
Future<void> openTab(WidgetTester tester, String key) async {
  final finder = find.text(t(key)).first;
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

void main() {
  void test(String description, Future<void> Function(WidgetTester) body) {
    testWidgets(description, (tester) async {
      // Wide enough for the side rail layout. Tall enough that the long lists
      // (calendar grid, dashboard bands) are laid out on stage: a widget that
      // never gets built cannot be found by a test.
      tester.view.physicalSize = const Size(1200, 5200);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      await body(tester);
      // Let the real-time timers the plan-sync provider created run out, so
      // flutter_test's pending-timer check stays honest.
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 50)));
      await tester.pump();
      await tearDownApp(tester);
    });
  }

  /// Picks a destination from the wide-layout side rail.
  Future<void> open(WidgetTester tester, String key) => openTab(tester, key);

  test('starts on the dashboard in RTL', (tester) async {
    await pumpApp(tester);

    expect(find.text('StudyFlow'), findsWidgets);
    expect(find.text(t('dashboard')), findsWidgets);
    expect(
      Directionality.of(tester.element(find.text(t('dashboard')).first)),
      TextDirection.rtl,
    );
  });

  test('every destination is reachable from the side rail', (tester) async {
    await pumpApp(tester);

    for (final key in [
      'calendar',
      'timer',
      'planner',
      'analytics',
      'subjects',
      'exams',
      'notes',
      'settings',
      'dashboard',
    ]) {
      await open(tester, key);
      // The destination is selected (bold ink pill) and its page has an app bar.
      expect(
        find.text(t(key)),
        findsWidgets,
        reason: '$key page should render',
      );
      expect(find.byType(Scaffold), findsWidgets);
    }
  });

  test('the calendar opens on the current Jalali month', (tester) async {
    await pumpApp(tester);
    await open(tester, 'calendar');

    final s = S(_fa);
    final today = DateTime.now();
    final j = JDate.fromGregorian(today);
    // Header shows the month + year and the grid marks today with its number.
    expect(
      find.text('${s.monthName(j.month)} ${toFaDigits('${j.year}')}'),
      findsWidgets,
    );
    expect(find.text(toFaDigits('${j.day}')), findsWidgets);
    // Weekday header starts with Saturday.
    expect(find.text('ش'), findsOneWidget);
  });

  test('moving the calendar back a month keeps the grid consistent', (
    tester,
  ) async {
    await pumpApp(tester);
    await open(tester, 'calendar');

    final s = S(_fa);
    final j = JDate.fromGregorian(DateTime.now()).monthStart.addMonths(-1);
    await tester.tap(find.byIcon(Icons.chevron_right).first);
    await tester.pumpAndSettle();

    expect(
      find.text('${s.monthName(j.month)} ${toFaDigits('${j.year}')}'),
      findsWidgets,
    );
    // The grid never shows a day number above 31.
    expect(find.text('۳۲'), findsNothing);
  });

  test('analytics can switch ranges without errors', (tester) async {
    await pumpApp(tester);
    await open(tester, 'analytics');

    for (final key in ['range7', 'range30', 'rangeMonth', 'rangeAll']) {
      // The ranges are chips in a bar; the header repeats the active label, so
      // tap the last match (the chip renders after the header in the tree).
      await tester.tap(find.text(t(key)).last);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: '$key range broke');
      expect(find.text(t(key)), findsWidgets);
    }
    // With no sessions yet the page explains itself instead of drawing nothing.
    expect(find.text(t('noData')), findsOneWidget);
  });

  test('study time shows up in the dashboard, calendar and analytics', (
    tester,
  ) async {
    await pumpApp(tester);
    final container = containerOf(tester);
    final today = DateTime.now();
    await container.read(repoProvider).addSession(
          subjectId: null,
          start: today.subtract(const Duration(hours: 2)),
          end: today.subtract(const Duration(hours: 1)),
          seconds: 3600,
          mode: 'stopwatch',
        );
    await tester.pumpAndSettle();

    // Dashboard: today's focus headline is there.
    expect(find.text(t('todayFocus')), findsOneWidget);
    // Calendar: the selected day lists the session and its length.
    await open(tester, 'calendar');
    expect(find.text('۶۰ ${t('min')}'), findsWidgets);
    // Analytics: the headline adds it up too.
    await open(tester, 'analytics');
    expect(find.textContaining('۶۰'), findsWidgets);
  });

  test('adding an exam opens the Jalali date picker', (tester) async {
    await pumpApp(tester);
    await open(tester, 'exams');

    await tester.tap(find.byType(NAddButton).first);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).first, 'ریاضی');
    await tester.tap(find.text(t('save')));
    await tester.pumpAndSettle();

    // The picker is ours: Jalali weekday names and month name, no Gregorian
    // Material picker.
    expect(find.text(t('pickDate')), findsOneWidget);
    final s = S(_fa);
    final now = JDate.fromGregorian(DateTime.now());
    // The month is part of "<month> <year>" in the picker header.
    expect(find.textContaining(s.monthName(now.month)), findsWidgets);
    expect(find.byType(CalendarDatePicker), findsNothing);

    // Pick a shortcut day and confirm: the exam lands on that day.
    await tester.tap(find.text(t('plus7')));
    await tester.pumpAndSettle();
    await tester.tap(find.text(t('choose')));
    await tester.pumpAndSettle();

    expect(find.text('ریاضی'), findsOneWidget);
  });

  test(
    'cancelling the exam date picker saves nothing but keeps the form clean',
    (tester) async {
      await pumpApp(tester);
      await open(tester, 'exams');

      await tester.tap(find.byType(NAddButton).first);
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextFormField).first, 'شیمی');
      await tester.tap(find.text(t('save')));
      await tester.pumpAndSettle();

      // The date is mandatory, so dismissing explains it and re-opens the picker.
      await tester.tap(find.text(t('noDate')));
      await tester.pumpAndSettle();
      expect(find.text(t('pickDate')), findsOneWidget);
      expect(find.text(t('dateRequired')), findsOneWidget);
    },
  );

  test('the planner date is optional', (tester) async {
    await pumpApp(tester);
    await open(tester, 'planner');

    await tester.tap(find.byType(NAddButton).first);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).first, 'مرور فصل ۲');
    await tester.tap(find.text(t('save')));
    await tester.pumpAndSettle();

    expect(find.text(t('pickDate')), findsOneWidget);
    await tester.tap(find.text(t('noDate')));
    await tester.pumpAndSettle();
    // Saved without a due date.
    expect(find.text('مرور فصل ۲'), findsOneWidget);
    expect(find.text(t('pickDate')), findsNothing);
  });

  group('phone layout', () {
    // A narrow screen: the eight-strong bottom bar has to scroll, and every
    // destination must still be reachable (this used to silently drop three).
    Future<void> pumpPhone(WidgetTester tester) async {
      // A tall phone: the point of these tests is width, not vertical room.
      tester.view.physicalSize = const Size(390, 1600);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      await pumpApp(tester);
    }

    testWidgets('all nine tabs are reachable from the scrolling bar', (
      tester,
    ) async {
      await pumpPhone(tester);
      expect(find.byType(BottomNavigationBar), findsNothing);

      for (final key in [
        'calendar',
        'log',
        'timer',
        'planner',
        'analytics',
        'subjects',
        'exams',
        'notes',
        'settings',
        'dashboard',
      ]) {
        // The bar scrolls; ensureVisible brings the tab into the viewport
        // whatever the text direction.
        await tester.ensureVisible(find.text(t(key)).first);
        await tester.pumpAndSettle();
        await tester.tap(find.text(t(key)).first, warnIfMissed: false);
        await tester.pumpAndSettle();
        expect(find.text(t(key)), findsWidgets, reason: '$key should render');
      }
      await tearDownApp(tester);
    });

    // Every screen must lay out on a 390 px wide phone without an overflow.
    testWidgets('no screen overflows at phone width', (tester) async {
      await pumpPhone(tester);
      for (final key in [
        'log',
        'planner',
        'timer',
        'analytics',
        'subjects',
        'exams',
        'notes',
        'settings',
        'dashboard',
      ]) {
        final item = find.text(t(key)).first;
        await tester.ensureVisible(item);
        await tester.pumpAndSettle();
        await tester.tap(item, warnIfMissed: false);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: '$key overflowed');
        // A phone-sized screen must not produce overflow exceptions; takeException
        // is checked both before and after settling the next frame.
        await tester.pump(const Duration(milliseconds: 50));
        expect(tester.takeException(), isNull, reason: '$key overflowed late');
      }
      await tearDownApp(tester);
    });
  });

  test('adding a subject shows up in the list', (tester) async {
    await pumpApp(tester);
    await open(tester, 'subjects');
    expect(find.text(t('empty')), findsOneWidget);

    await tester.tap(find.byType(FloatingActionButton));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).first, 'ریاضی');
    await tester.tap(find.text(t('save')));
    await tester.pumpAndSettle();

    expect(find.text('ریاضی'), findsOneWidget);
  });

  test('an empty subject name is rejected', (tester) async {
    await pumpApp(tester);
    await open(tester, 'subjects');

    await tester.tap(find.byType(FloatingActionButton));
    await tester.pumpAndSettle();
    await tester.tap(find.text(t('save')));
    await tester.pumpAndSettle();

    expect(find.text(t('required')), findsOneWidget); // dialog stays open
    expect(find.byType(TextFormField), findsNWidgets(2));
  });

  test('a non-numeric weekly goal is rejected', (tester) async {
    await pumpApp(tester);
    await open(tester, 'subjects');

    await tester.tap(find.byType(FloatingActionButton));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).first, 'شیمی');
    await tester.enterText(find.byType(TextFormField).last, 'abc');
    await tester.tap(find.text(t('save')));
    await tester.pumpAndSettle();

    expect(find.text(t('invalidNumber')), findsOneWidget);
  });

  test('timer starts, runs and can be stopped', (tester) async {
    await pumpApp(tester);
    await open(tester, 'timer');
    expect(find.text('۰۰:۰۰'), findsOneWidget);

    await tester.tap(find.text(t('start')));
    await tester.pump();
    await tester.pump(const Duration(seconds: 2));
    expect(find.text(t('pause')), findsOneWidget);

    await tester.tap(find.text(t('stop')));
    await tester.pumpAndSettle();
    expect(find.text(t('start')), findsOneWidget);
    expect(find.text('۰۰:۰۰'), findsOneWidget);
  });

  test('the mode picker is disabled while the timer runs', (tester) async {
    await pumpApp(tester);
    await open(tester, 'timer');

    await tester.tap(find.text(t('start')));
    await tester.pump();
    await tester.tap(find.text(t('pomodoro')).last);
    await tester.pump();
    // Still in stopwatch mode: the clock label is the stopwatch badge.
    expect(find.text(t('stopwatch')), findsWidgets);

    await tester.tap(find.text(t('stop')));
    await tester.pumpAndSettle();
  });

  test('English locale renders the English copy in LTR', (tester) async {
    // Catch the first layout error while the tree is alive: the default
    // reporting happens at teardown, when the offending widget is already gone.
    final captured = <FlutterErrorDetails>[];
    final previous = FlutterError.onError;
    FlutterError.onError = captured.add;
    await pumpApp(tester, locale: const Locale('en'));
    FlutterError.onError = previous;
    if (captured.isNotEmpty) {
      // Find which Row actually overflows, then walk up its element tree so
      // the log names the widget that owns it (the render creator string is
      // truncated right where it would be useful).
      final out = <String>[];
      for (final ro in tester.allRenderObjects) {
        if (ro is! RenderFlex) continue;
        var need = 0.0;
        ro.visitChildren((c) {
          if (c is RenderBox && c.hasSize) {
            need += c.size.width;
          } else {
            need = double.infinity;
          }
        });
        if (need > ro.size.width + 0.5) {
          final el = tester.allElements
              .where((e) => identical(e.renderObject, ro))
              .toList();
          final chain = <String>[];
          el.firstOrNull?.visitAncestorElements((a) {
            chain.add(a.widget.runtimeType.toString());
            return chain.length < 14;
          });
          final texts = <String>[];
          void collect(Element e) {
            if (e.widget is Text) {
              texts.add((e.widget as Text).data ?? '');
            }
            e.visitChildElements(collect);
          }

          for (final e in el) {
            collect(e);
          }
          out.add('OVERFLOW ${need.toStringAsFixed(0)}/${ro.size.width} :: '
              '${chain.take(6).join(' <- ')} :: TEXTS=${texts.join('|')}');
          if (out.length >= 3) break;
        }
      }
      fail(out.join('\n'));
    }

    expect(find.text('Dashboard'), findsWidgets);
    expect(find.text('Settings'), findsWidgets);
    expect(
      Directionality.of(tester.element(find.text('Dashboard').first)),
      TextDirection.ltr,
    );
  });

  test('choosing English persists the choice', (tester) async {
    await pumpApp(tester);
    await open(tester, 'settings');

    await tester.tap(find.text('EN'));
    await tester.pumpAndSettle();

    // The choice is stored so it survives a restart.
    final repo = containerOf(tester).read(repoProvider);
    expect(await repo.getSetting('locale'), 'en');
  });
}
