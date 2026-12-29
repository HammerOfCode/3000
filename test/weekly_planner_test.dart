import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_ready/weekly_planner_page.dart';

import 'widget_test.dart' show preferences, signIn;

void main() {
  testWidgets('the navigation menu opens the weekly planner', (tester) async {
    await signIn(tester, await preferences());
    await tester.tap(find.byTooltip('Open navigation menu'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Week planner'));
    await tester.pumpAndSettle();
    expect(find.byType(WeeklyPlannerPage), findsOneWidget);
    expect(find.text('0 visits this week'), findsOneWidget);
  });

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

    for (var visit = 0; visit < 2; visit++) {
      await tester.tap(find.byTooltip('Log a visit'));
      await tester.pumpAndSettle();
    }
    expect(find.text('2 visits this week'), findsOneWidget);

    final nextWeek = find.byKey(const ValueKey('2026-11-23'));
    await tester.ensureVisible(nextWeek);
    await tester.tap(nextWeek);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('2026-11-23')), findsOneWidget);
    expect(find.text('0 visits this week'), findsOneWidget);
    expect(
      tester
          .widget<IconButton>(
            find.byWidgetPredicate(
              (widget) =>
                  widget is IconButton && widget.tooltip == 'Log a visit',
            ),
          )
          .onPressed,
      isNull,
    );

    final originalDay = find.byKey(const ValueKey(day));
    await tester.ensureVisible(originalDay);
    await tester.tap(originalDay);
    await tester.pumpAndSettle();
    expect(find.text('2 visits this week'), findsOneWidget);
    await tester.scrollUntilVisible(find.byTooltip('Remove a visit'), 150);
    await tester.tap(find.byTooltip('Remove a visit'));
    await tester.pumpAndSettle();
    expect(find.text('1 visit this week'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await openPlanner();
    expect(find.text('1 visit this week'), findsOneWidget);
    await tester.scrollUntilVisible(plan, 150);
    expect(
      tester.widget<SwitchListTile>(find.byType(SwitchListTile)).value,
      isTrue,
    );
  });

  testWidgets('the month includes selectable dates in both overlapping weeks', (
    tester,
  ) async {
    final prefs = await preferences();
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

    await tester.ensureVisible(find.byTooltip('Next month'));
    await tester.tap(find.byTooltip('Next month'));
    await tester.pumpAndSettle();
    expect(find.text('January 2027'), findsOneWidget);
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
