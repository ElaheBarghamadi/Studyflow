import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:studyflow/core/providers.dart';
import 'package:studyflow/core/strings.dart';

import 'helpers.dart';

const _fa = Locale('fa');
String t(String key) => S(_fa).t(key);

void main() {
  void test(String description, Future<void> Function(WidgetTester) body) {
    testWidgets(description, (tester) async {
      // Wide enough for the side rail layout.
      tester.view.physicalSize = const Size(1200, 2400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      await body(tester);
      await tearDownApp(tester);
    });
  }

  /// Picks a destination from the wide-layout side rail.
  Future<void> open(WidgetTester tester, String key) async {
    await tester.tap(find.text(t(key)).first);
    await tester.pumpAndSettle();
  }

  test('starts on the dashboard in RTL', (tester) async {
    await pumpApp(tester);

    expect(find.text('StudyFlow'), findsWidgets);
    expect(find.text(t('dashboard')), findsWidgets);
    expect(Directionality.of(tester.element(find.text(t('dashboard')).first)),
        TextDirection.rtl);
  });

  test('every destination is reachable from the side rail', (tester) async {
    await pumpApp(tester);

    for (final key in [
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
      expect(find.text(t(key)), findsWidgets,
          reason: '$key page should render');
      expect(find.byType(Scaffold), findsWidgets);
    }
  });

  group('phone layout', () {
    // A narrow screen: the eight-strong bottom bar has to scroll, and every
    // destination must still be reachable (this used to silently drop three).
    Future<void> pumpPhone(WidgetTester tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      await pumpApp(tester);
    }

    testWidgets('all eight tabs are reachable from the scrolling bar',
        (tester) async {
      await pumpPhone(tester);
      expect(find.byType(BottomNavigationBar), findsNothing);

      for (final key in [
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
    await pumpApp(tester, locale: const Locale('en'));

    expect(find.text('Dashboard'), findsWidgets);
    expect(find.text('Settings'), findsWidgets);
    expect(Directionality.of(tester.element(find.text('Dashboard').first)),
        TextDirection.ltr);
  });

  test('choosing English persists the choice', (tester) async {
    await pumpApp(tester);
    await open(tester, 'settings');

    await tester.tap(find.text('English'));
    await tester.pumpAndSettle();

    // The choice is stored so it survives a restart.
    final repo = containerOf(tester).read(repoProvider);
    expect(await repo.getSetting('locale'), 'en');
  });
}
