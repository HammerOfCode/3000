import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_ready/gym_membership.dart';
import 'package:gym_ready/weekly_planner_page.dart';

import 'widget_test.dart' show preferences, signIn;

final _logVisitButton = find.byWidgetPredicate(
  (widget) => widget is IconButton && widget.tooltip == 'Log a visit',
);

void main() {
  test('membership terms use calendar months and clamp shorter months', () {
    expect(
      GymMembership(start: DateTime(2026, 11, 14), months: 3).end,
      DateTime(2027, 2, 14),
    );
    expect(
      GymMembership(start: DateTime(2027, 1, 31), months: 1).end,
      DateTime(2027, 2, 28),
    );
    expect(
      GymMembership(start: DateTime(2028, 1, 31), months: 1).end,
      DateTime(2028, 2, 29),
    );
  });

  testWidgets('the navigation menu opens the weekly planner', (tester) async {
    await signIn(tester, await preferences());
    await tester.tap(find.byTooltip('Open navigation menu'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Week planner'));
    await tester.pumpAndSettle();
    expect(find.byType(WeeklyPlannerPage), findsOneWidget);
    expect(find.text('0 visits this week'), findsOneWidget);
  });

  for (final reduceMotion in [false, true]) {
    testWidgets(
      'planner month and visit feedback with reduced motion $reduceMotion',
      (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = const Size(412, 950);
        addTearDown(tester.view.resetDevicePixelRatio);
        addTearDown(tester.view.resetPhysicalSize);
        final prefs = await preferences();
        await tester.pumpWidget(
          MaterialApp(
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(
                context,
              ).copyWith(disableAnimations: reduceMotion),
              child: child!,
            ),
            home: WeeklyPlannerPage(
              preferences: prefs,
              today: DateTime(2026, 11, 20),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final november = find.byKey(const ValueKey('2026-11-20'));
        final december = find.byKey(const ValueKey('2026-12-15'));
        Future<void> changeMonth(String arrow, Finder day, Matcher dx) async {
          await tester.tap(find.byTooltip(arrow));
          await tester.pump();
          final slide = find.ancestor(
            of: day,
            matching: find.descendant(
              of: find.byType(WeeklyPlannerPage),
              matching: find.byType(SlideTransition),
            ),
          );
          expect(day, findsOneWidget);
          if (reduceMotion) {
            expect(slide, findsNothing);
          } else {
            expect(tester.widget<SlideTransition>(slide).position.value.dx, dx);
          }
          await tester.pumpAndSettle();
        }

        await changeMonth('Next month', december, lessThan(0));
        expect(november, findsNothing);
        await changeMonth('Previous month', november, greaterThan(0));
        expect(december, findsNothing);

        final highlight = find.descendant(
          of: november,
          matching: find.byWidgetPredicate((widget) {
            if (widget is! DecoratedBox ||
                widget.position != DecorationPosition.foreground) {
              return false;
            }
            final decoration = widget.decoration;
            if (decoration is! ShapeDecoration) return false;
            final shape = decoration.shape;
            return shape is RoundedRectangleBorder && shape.side.color.a > 0;
          }),
        );
        expect(highlight, findsNothing);
        await tester.scrollUntilVisible(_logVisitButton, 150);
        await tester.pumpAndSettle();
        await tester.tap(_logVisitButton);
        await tester.pump();
        await tester.pump();
        expect(
          tester.widget<Semantics>(november).properties.label,
          contains('1 visit'),
        );
        expect(find.text('1 day attended'), findsOneWidget);
        expect(highlight, reduceMotion ? findsNothing : findsOneWidget);
        await tester.pumpAndSettle();
        expect(highlight, findsNothing);

        await tester.tap(find.byTooltip('Remove a visit'));
        await tester.pump();
        await tester.pump();
        expect(
          tester.widget<Semantics>(november).properties.label,
          contains('0 visits'),
        );
        expect(find.text('0 days attended'), findsOneWidget);
        expect(highlight, findsNothing);
      },
    );
  }

  testWidgets('plans and visit counts persist for the selected calendar week', (
    tester,
  ) async {
    final prefs = await preferences();
    const day = '2026-11-20';
    final today = DateTime(2026, 11, 20, 11);
    Future<void> openPlanner() async {
      await tester.pumpWidget(
        MaterialApp(
          home: WeeklyPlannerPage(preferences: prefs, today: today),
        ),
      );
      await tester.pumpAndSettle();
    }

    await openPlanner();
    expect(find.byKey(const ValueKey(day)), findsOneWidget);
    expect(find.byKey(const ValueKey('2026-11-16')), findsOneWidget);
    expect(find.byKey(const ValueKey('2026-11-22')), findsOneWidget);

    final plan = find.text('Plan gym day');
    await tester.scrollUntilVisible(plan, 150);
    await tester.tap(plan);
    await tester.pumpAndSettle();
    expect(
      tester.widget<SwitchListTile>(find.byType(SwitchListTile)).value,
      isTrue,
    );
    expect(find.text('0 visits this week'), findsOneWidget);
    expect(find.text('0 days attended'), findsOneWidget);

    for (var visit = 0; visit < 2; visit++) {
      await tester.tap(find.byTooltip('Log a visit'));
      await tester.pumpAndSettle();
    }
    expect(find.text('2 visits this week'), findsOneWidget);
    expect(find.text('1 day attended'), findsOneWidget);
    expect(tester.widget<IconButton>(_logVisitButton).onPressed, isNull);
    expect(find.text('Daily visit limit reached.'), findsOneWidget);

    final nextWeek = find.byKey(const ValueKey('2026-11-23'));
    await tester.ensureVisible(nextWeek);
    await tester.tap(nextWeek);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('2026-11-23')), findsOneWidget);
    expect(find.text('0 visits this week'), findsOneWidget);
    expect(tester.widget<IconButton>(_logVisitButton).onPressed, isNull);

    final originalDay = find.byKey(const ValueKey(day));
    await tester.ensureVisible(originalDay);
    await tester.tap(originalDay);
    await tester.pumpAndSettle();
    expect(find.text('2 visits this week'), findsOneWidget);
    await tester.scrollUntilVisible(find.byTooltip('Remove a visit'), 150);
    await tester.tap(find.byTooltip('Remove a visit'));
    await tester.pumpAndSettle();
    expect(find.text('1 visit this week'), findsOneWidget);
    expect(tester.widget<IconButton>(_logVisitButton).onPressed, isNotNull);

    await tester.pumpWidget(const SizedBox.shrink());
    await openPlanner();
    expect(find.text('1 visit this week'), findsOneWidget);
    expect(find.text('1 day attended'), findsOneWidget);
    await tester.scrollUntilVisible(plan, 150);
    expect(
      tester.widget<SwitchListTile>(find.byType(SwitchListTile)).value,
      isTrue,
    );
  });

  testWidgets('older visit counts above the limit can still be corrected', (
    tester,
  ) async {
    final prefs = await preferences();
    await prefs.setString(
      'planner.day.v1.2026-11-20',
      '{"planned":false,"visits":3}',
    );
    await tester.pumpWidget(
      MaterialApp(
        home: WeeklyPlannerPage(
          preferences: prefs,
          today: DateTime(2026, 11, 20),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('3 visits this week'), findsOneWidget);
    final removeVisit = find.byTooltip('Remove a visit');
    await tester.scrollUntilVisible(removeVisit, 150);
    expect(tester.widget<IconButton>(_logVisitButton).onPressed, isNull);
    await tester.tap(removeVisit);
    await tester.pumpAndSettle();
    expect(find.text('2 visits this week'), findsOneWidget);
  });

  testWidgets('membership expiry is saved and marked on the calendar', (
    tester,
  ) async {
    final prefs = await preferences();
    final today = DateTime(2026, 11, 14);
    Future<void> openPlanner() async {
      await tester.pumpWidget(
        MaterialApp(
          home: WeeklyPlannerPage(preferences: prefs, today: today),
        ),
      );
      await tester.pumpAndSettle();
    }

    await openPlanner();
    await tester.tap(find.text('Add membership'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Duration (months)'),
      '3',
    );
    await tester.tap(find.text('Save membership'));
    await tester.pumpAndSettle();

    await tester.pumpWidget(const SizedBox.shrink());
    await openPlanner();
    final dates = MaterialLocalizations.of(
      tester.element(find.byType(WeeklyPlannerPage)),
    );
    final end = dates.formatShortDate(DateTime(2027, 2, 14));
    expect(find.text('Ends $end\n92 days left'), findsOneWidget);
    await tester.tap(find.text('Membership'));
    await tester.pumpAndSettle();
    expect(find.text('Edit membership'), findsOneWidget);
    expect(
      tester
          .widget<TextFormField>(
            find.widgetWithText(TextFormField, 'Duration (months)'),
          )
          .controller!
          .text,
      '3',
    );
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();

    for (var month = 0; month < 3; month++) {
      await tester.tap(find.byTooltip('Next month'));
      await tester.pumpAndSettle();
    }
    final endDay = find.byKey(const ValueKey('2027-02-14'));
    expect(
      tester.widget<Semantics>(endDay).properties.label,
      contains('Membership ends on this date.'),
    );
    await tester.tap(endDay);
    await tester.pumpAndSettle();
    final expiryNote = find.text('Membership ends on this date.');
    await tester.scrollUntilVisible(expiryNote, 150);
    expect(expiryNote, findsOneWidget);
  });

  testWidgets('the month includes selectable dates in both overlapping weeks', (
    tester,
  ) async {
    final prefs = await preferences();
    for (final day in ['2026-11-30', '2026-12-01', '2026-12-02']) {
      await prefs.setString(
        'planner.day.v1.$day',
        '{"planned":false,"visits":1}',
      );
    }
    await tester.pumpWidget(
      MaterialApp(
        home: WeeklyPlannerPage(
          preferences: prefs,
          today: DateTime(2026, 12, 20),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('December 2026'), findsOneWidget);
    expect(find.text('2 days attended'), findsOneWidget);
    expect(find.byKey(const ValueKey('2026-11-30')), findsOneWidget);
    expect(find.byKey(const ValueKey('2026-12-01')), findsOneWidget);
    expect(find.byKey(const ValueKey('2026-12-31')), findsOneWidget);
    expect(find.byKey(const ValueKey('2027-01-03')), findsOneWidget);
    expect(find.byKey(const ValueKey('2027-01-04')), findsNothing);

    final overlapDay = find.byKey(const ValueKey('2027-01-03'));
    await tester.ensureVisible(overlapDay);
    await tester.tap(overlapDay);
    await tester.pumpAndSettle();
    expect(tester.widget<Semantics>(overlapDay).properties.selected, isTrue);
    expect(find.text('December 2026'), findsOneWidget);
    expect(find.text('2 days attended'), findsOneWidget);

    await tester.ensureVisible(find.byTooltip('Next month'));
    await tester.tap(find.byTooltip('Next month'));
    await tester.pumpAndSettle();
    expect(find.text('January 2027'), findsOneWidget);
    expect(find.text('0 days attended'), findsOneWidget);
    expect(find.byKey(const ValueKey('2027-01-31')), findsOneWidget);
    expect(find.byKey(const ValueKey('2027-02-01')), findsNothing);

    await tester.tap(find.text('Today'));
    await tester.pumpAndSettle();
    expect(find.text('December 2026'), findsOneWidget);
    expect(
      tester
          .widget<Semantics>(find.byKey(const ValueKey('2026-12-20')))
          .properties
          .selected,
      isTrue,
    );
  });
}
