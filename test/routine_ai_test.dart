import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_ready/routine.dart';
import 'package:gym_ready/routine_ai.dart';
import 'package:gym_ready/workout_page.dart';

class _TestAi implements RoutineAi {
  _TestAi({this.installed = true, this.response = '{"choices":[2,2,1,1]}'});

  final bool installed;
  final FutureOr<String> response;
  int generations = 0;
  int downloads = 0;

  @override
  bool get supported => true;

  @override
  Future<bool> hasModel() async => installed;

  @override
  Future<void> downloadModel(void Function(double) onProgress) async {
    downloads++;
    onProgress(1);
  }

  @override
  Future<String> generate(String prompt) async {
    generations++;
    return response;
  }
}

Future<void> _openWorkout(
  WidgetTester tester,
  _TestAi ai, {
  bool reduceMotion = false,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      builder: reduceMotion
          ? (context, child) => MediaQuery(
              data: MediaQuery.of(context).copyWith(disableAnimations: true),
              child: child!,
            )
          : null,
      home: Scaffold(
        body: WorkoutPage(available: {}, ai: ai),
      ),
    ),
  );
  for (final area in ['Chest', 'Back']) {
    await tester.tap(find.text(area));
    await tester.pumpAndSettle();
  }
}

Future<void> _tap(WidgetTester tester, String label) async {
  final target = find.text(label);
  await tester.scrollUntilVisible(target, 100);
  await tester.pumpAndSettle();
  await tester.tap(target);
  await tester.pumpAndSettle();
}

void main() {
  final baseline = buildRoutine(
    areas: {BodyArea.chest, BodyArea.back},
    available: {},
    minutes: 15,
    experience: Experience.beginner,
  );

  test(
    'AI can choose an available alternative within each existing slot',
    () async {
      final routine = await chooseAiRoutine(
        baseline: baseline,
        available: {},
        experience: Experience.beginner,
        minutes: 15,
        generate: (prompt) async {
          expect(prompt, contains('Wall push-up'));
          expect(prompt, isNot(contains('Machine chest press')));
          return '{"choices":[2,2,1,1]}';
        },
      );
      expect(routine?.first.exercise.name, 'Wall push-up');
      expect(routine?[1].exercise.name, 'Reverse snow angel');
      expect(
        routine?.map((item) => item.movement),
        baseline.map((item) => item.movement),
      );
    },
  );

  test('AI results with missing or unknown choices are rejected', () async {
    for (final response in [
      '{"choices":[1]}',
      '{"choices":[3,1,1,1]}',
      'Try a machine chest press.',
    ]) {
      final routine = await chooseAiRoutine(
        baseline: baseline,
        available: {},
        experience: Experience.beginner,
        minutes: 15,
        generate: (_) async => response,
      );
      expect(routine, isNull);
    }
  });

  test('AI rejects reusing an exercise across long-workout slots', () async {
    final extended = buildRoutine(
      areas: {BodyArea.chest, BodyArea.back},
      available: const {},
      minutes: 120,
      experience: Experience.beginner,
    );
    final routine = await chooseAiRoutine(
      baseline: extended,
      available: const {},
      experience: Experience.beginner,
      minutes: 120,
      generate: (_) async =>
          '{"choices":[${List.filled(extended.length, 1).join(',')}]}',
    );
    expect(routine, isNull);
  });

  testWidgets('the workout builder shows the hour options and an estimate', (
    tester,
  ) async {
    await _openWorkout(tester, _TestAi());
    expect(find.text('1 hour'), findsOneWidget);
    await _tap(tester, '2 hours');
    await _tap(tester, 'Build routine');
    expect(find.textContaining('Estimated workout time'), findsOneWidget);
  });

  testWidgets('the toggle selects the regular builder or Gemma', (
    tester,
  ) async {
    final ai = _TestAi();
    await _openWorkout(tester, ai);
    await _tap(tester, 'Build routine');
    expect(find.text('Knee push-up'), findsOneWidget);
    expect(ai.generations, 0);

    final toggle = find.text('Use AI');
    await tester.ensureVisible(toggle);
    await tester.tap(toggle);
    await tester.pumpAndSettle();
    await _tap(tester, 'Build routine');
    expect(find.text('Wall push-up'), findsOneWidget);
    expect(find.text('Exercise choices by Gemma'), findsOneWidget);
    expect(ai.generations, 1);
  });

  testWidgets('exercise count is clamped by time and used by both builders', (
    tester,
  ) async {
    final ai = _TestAi(response: '{"choices":[2,2]}');
    await _openWorkout(tester, ai);
    final fewer = find.byTooltip('Fewer exercises');
    final moreButton = find.byWidgetPredicate(
      (widget) => widget is IconButton && widget.tooltip == 'More exercises',
    );
    Finder selectedCount(int count) => find.byWidgetPredicate(
      (widget) =>
          widget is Text &&
          widget.semanticsLabel == '$count exercises selected',
    );
    Future<void> removeExercise() async {
      await tester.scrollUntilVisible(fewer, 100);
      await tester.tap(fewer);
      await tester.pumpAndSettle();
    }

    await _tap(tester, '2 hours');
    await removeExercise();
    expect(selectedCount(7), findsOneWidget);
    await tester.ensureVisible(find.text('15 min'));
    await _tap(tester, '15 min');
    expect(selectedCount(4), findsOneWidget);
    expect(tester.widget<IconButton>(moreButton).onPressed, isNull);

    await removeExercise();
    await removeExercise();
    expect(selectedCount(2), findsOneWidget);
    expect(
      tester
          .widget<IconButton>(
            find.byWidgetPredicate(
              (widget) =>
                  widget is IconButton && widget.tooltip == 'Fewer exercises',
            ),
          )
          .onPressed,
      isNull,
    );
    final twoExercises = find.textContaining('2 exercises ·');
    await _tap(tester, 'Build routine');
    expect(twoExercises, findsOneWidget);

    await tester.ensureVisible(find.text('Use AI'));
    await _tap(tester, 'Use AI');
    await _tap(tester, 'Build routine');
    expect(twoExercises, findsOneWidget);
    expect(find.text('Exercise choices by Gemma'), findsOneWidget);
    expect(ai.generations, 1);
  });

  for (final reduceMotion in [false, true]) {
    testWidgets(
      reduceMotion
          ? 'AI generation uses a still indicator and jumps to the result with reduced motion'
          : 'AI generation spins, then fades and scrolls to the first exercise',
      (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = const Size(400, 540);
        addTearDown(tester.view.resetDevicePixelRatio);
        addTearDown(tester.view.resetPhysicalSize);

        final response = Completer<String>();
        await _openWorkout(
          tester,
          _TestAi(response: response.future),
          reduceMotion: reduceMotion,
        );
        final scroll = tester.state<ScrollableState>(find.byType(Scrollable));
        scroll.position.jumpTo(scroll.position.maxScrollExtent);
        await tester.pumpAndSettle();
        await _tap(tester, 'Use AI');
        final buildButton = find.widgetWithText(FilledButton, 'Build routine');
        await tester.scrollUntilVisible(buildButton, 100);
        await tester.pumpAndSettle();
        await tester.tap(buildButton);
        await tester.pump();

        final busy = find.widgetWithText(
          FilledButton,
          'Building your routine…',
        );
        expect(busy, findsOneWidget);
        expect(tester.widget<FilledButton>(busy).onPressed, isNull);
        expect(
          find.descendant(
            of: busy,
            matching: reduceMotion
                ? find.byIcon(Icons.hourglass_top)
                : find.byType(CircularProgressIndicator),
          ),
          findsOneWidget,
        );
        expect(find.text('Your routine'), findsNothing);

        scroll.position.jumpTo(0);
        await tester.pump();
        response.complete('{"choices":[2,2,1,1]}');
        final resultFade = find.byType(
          SliverFadeTransition,
          skipOffstage: false,
        );
        for (
          var frame = 0;
          frame < 8 && resultFade.evaluate().isEmpty;
          frame++
        ) {
          await tester.pump(const Duration(milliseconds: 16));
        }
        expect(resultFade, findsOneWidget);
        final fade = tester.widget<SliverFadeTransition>(resultFade);
        if (reduceMotion) {
          expect(fade.opacity.value, 1);
        } else {
          expect(fade.opacity.value, lessThan(1));
        }
        await tester.pumpAndSettle();
        expect(fade.opacity.value, 1);
        expect(find.text('Building your routine…'), findsNothing);
        expect(find.text('Wall push-up').hitTestable(), findsOneWidget);
        expect(scroll.position.pixels, greaterThan(0));
      },
    );
  }

  testWidgets('missing model offers a download and keeps the regular builder', (
    tester,
  ) async {
    final ai = _TestAi(installed: false);
    await _openWorkout(tester, ai);
    await _tap(tester, 'Use AI');
    expect(find.text('Download Gemma · 2.4 GiB'), findsOneWidget);
    await _tap(tester, 'Build routine');
    expect(
      find.text('Gemma is unavailable. Used the regular builder.'),
      findsOneWidget,
    );
    expect(ai.generations, 0);
    expect(ai.downloads, 0);
  });

  testWidgets('exercise swaps replace the row directly with reduced motion', (
    tester,
  ) async {
    await _openWorkout(tester, _TestAi(), reduceMotion: true);
    await _tap(tester, 'Build routine');
    final swap = find.byTooltip('Swap Knee push-up');
    await tester.ensureVisible(swap);
    await tester.tap(swap);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Wall push-up'));
    await tester.pumpAndSettle();

    expect(find.text('Knee push-up'), findsNothing);
    final replacement = find.text('Wall push-up');
    expect(replacement, findsOneWidget);
    expect(
      find.ancestor(of: replacement, matching: find.byType(AnimatedSwitcher)),
      findsNothing,
    );
  });

  testWidgets('invalid AI output falls back to the regular routine', (
    tester,
  ) async {
    final ai = _TestAi(response: '{"choices":[999]}');
    await _openWorkout(tester, ai);
    await _tap(tester, 'Use AI');
    await _tap(tester, 'Build routine');
    expect(find.text('Knee push-up'), findsOneWidget);
    expect(
      find.text('Gemma could not finish. Used the regular builder.'),
      findsOneWidget,
    );
    expect(ai.generations, 1);
  });
}
