import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_ready/main.dart';
import 'package:gym_ready/workout_page.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<SharedPreferences> preferences() async {
  SharedPreferences.setMockInitialValues({});
  return SharedPreferences.getInstance();
}

Future<void> signIn(WidgetTester tester, SharedPreferences prefs) async {
  await tester.pumpWidget(GymReadyApp(preferences: prefs));
  await tester.enterText(find.byType(TextFormField).at(0), 'user');
  await tester.enterText(find.byType(TextFormField).at(1), 'user');
  final signInButton = find.text('Sign in');
  await tester.ensureVisible(signInButton);
  await tester.tap(signInButton);
  await tester.pumpAndSettle();
}

Finder _workoutScroll() => find.descendant(
  of: find.byType(WorkoutPage),
  matching: find.byType(Scrollable),
);

Finder _buildRoutineButton() =>
    find.widgetWithText(FilledButton, 'Build routine');

Future<void> _buildRoutine(WidgetTester tester) async {
  final button = _buildRoutineButton();
  await tester.scrollUntilVisible(button, 180, scrollable: _workoutScroll());
  await tester.pumpAndSettle();
  await tester.tap(button);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('machine search and My gym use the saved equipment checklist', (
    tester,
  ) async {
    final prefs = await preferences();
    await signIn(tester, prefs);
    await tester.tap(find.text('Equipment'));
    await tester.pumpAndSettle();

    final search = find.widgetWithText(TextField, 'Search machines or gear');
    final hackSquat = find.widgetWithText(
      CheckboxListTile,
      'Hack squat machine',
    );
    await tester.enterText(search, 'hack squat');
    await tester.pumpAndSettle();
    expect(hackSquat, findsOneWidget);
    final preview = find.descendant(
      of: find.byTooltip('View Hack squat machine details'),
      matching: find.byType(Image),
    );
    expect(preview, findsOneWidget);
    expect(tester.getSize(preview).shortestSide, greaterThanOrEqualTo(75));
    expect(find.text('Dumbbells'), findsNothing);
    await tester.ensureVisible(hackSquat);
    await tester.tap(hackSquat);
    await tester.pumpAndSettle();
    await tester.enterText(search, '');
    await tester.pumpAndSettle();
    await tester.tap(find.text('My gym'));
    await tester.pumpAndSettle();
    expect(tester.widget<CheckboxListTile>(hackSquat).value, isTrue);
    expect(find.text('Dumbbells'), findsNothing);

    await tester.pumpWidget(const SizedBox.shrink());
    await signIn(tester, prefs);
    await tester.tap(find.text('Equipment'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('My gym'));
    await tester.pumpAndSettle();
    expect(tester.widget<CheckboxListTile>(hackSquat).value, isTrue);
  });

  testWidgets('a workout photo can be opened from the exercise row', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(412, 880);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await signIn(tester, await preferences());
    await tester.tap(find.text('Workout'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Chest'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Legs'));
    await tester.pumpAndSettle();
    await _buildRoutine(tester);

    final photo = find.byTooltip('View Bodyweight squat photo');
    expect(photo, findsOneWidget);
    await tester.tap(photo);
    await tester.pumpAndSettle();
    final dialog = find.byType(AlertDialog);
    expect(dialog, findsOneWidget);
    expect(
      find.descendant(of: dialog, matching: find.byType(Image)),
      findsOneWidget,
    );
    final repDb = find.text('Exercise data by RepDB (repdb.co)');
    if (repDb.evaluate().isEmpty) {
      expect(find.textContaining('Wikimedia Commons'), findsOneWidget);
      expect(find.textContaining('CC BY'), findsOneWidget);
    } else {
      expect(repDb, findsOneWidget);
    }
    await tester.tap(find.text('Close'));
    await tester.pumpAndSettle();
    expect(dialog, findsNothing);
  });

  testWidgets('workout picker requires two areas and allows up to four', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(412, 880);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await signIn(tester, await preferences());
    await tester.tap(find.text('Workout'));
    await tester.pumpAndSettle();

    Future<void> expectCanBuild(bool enabled) async {
      final button = _buildRoutineButton();
      await tester.scrollUntilVisible(
        button,
        180,
        scrollable: _workoutScroll(),
      );
      expect(tester.widget<FilledButton>(button).onPressed != null, enabled);
      tester.state<ScrollableState>(_workoutScroll()).position.jumpTo(0);
      await tester.pumpAndSettle();
    }

    FilterChip area(String label) =>
        tester.widget<FilterChip>(find.widgetWithText(FilterChip, label));
    Future<void> pick(String label) async {
      await tester.tap(find.text(label));
      await tester.pumpAndSettle();
    }

    await expectCanBuild(false);
    await pick('Chest');
    await expectCanBuild(false);
    await pick('Back');
    await expectCanBuild(true);
    expect(area('Chest').selected, isTrue);
    expect(area('Back').selected, isTrue);
    await pick('Legs');
    await pick('Core');
    expect(area('Shoulders').onSelected, isNull);
    expect(area('Shoulders').selected, isFalse);
    await pick('Core');
    expect(area('Shoulders').onSelected, isNotNull);
    await pick('Shoulders');
    expect(area('Shoulders').selected, isTrue);
    expect(area('Arms').onSelected, isNull);
    await pick('Shoulders');
    await pick('Legs');
    await pick('Back');
    await expectCanBuild(false);

    await pick('Full body');
    expect(area('Chest').selected, isTrue);
    expect(area('Back').selected, isTrue);
    expect(area('Legs').selected, isTrue);
    expect(area('Core').selected, isTrue);
    await expectCanBuild(true);
  });

  testWidgets('mock login rejects invalid credentials and opens the app', (
    tester,
  ) async {
    final prefs = await preferences();
    await tester.pumpWidget(GymReadyApp(preferences: prefs));
    expect(find.text('Set & Station'), findsOneWidget);
    await tester.enterText(find.byType(TextFormField).at(0), 'user');
    await tester.enterText(find.byType(TextFormField).at(1), 'wrong');
    await tester.ensureVisible(find.text('Sign in'));
    await tester.tap(find.text('Sign in'));
    await tester.pumpAndSettle();
    expect(find.text('Use the demo ID and password.'), findsOneWidget);
    await tester.enterText(find.byType(TextFormField).at(1), 'user');
    await tester.ensureVisible(find.text('Sign in'));
    await tester.tap(find.text('Sign in'));
    await tester.pumpAndSettle();
    expect(find.text('Set & Station'), findsOneWidget);
    expect(find.text('Your measurements'), findsOneWidget);
  });

  testWidgets('profile validates and restores measurements after reopening', (
    tester,
  ) async {
    final prefs = await preferences();
    await signIn(tester, prefs);
    await tester.ensureVisible(find.text('Save profile'));
    await tester.tap(find.text('Save profile'));
    await tester.pumpAndSettle();
    expect(find.text('Enter a positive number.'), findsNWidgets(2));
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Height (cm)'),
      '175',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Weight (kg)'),
      '72.5',
    );
    await tester.enterText(
      find.widgetWithText(
        TextFormField,
        'Measured skeletal muscle mass (kg, optional)',
      ),
      '31',
    );
    await tester.ensureVisible(find.text('Save profile'));
    await tester.tap(find.text('Save profile'));
    await tester.pumpAndSettle();
    expect(find.text('Build a workout'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
    await signIn(tester, prefs);
    await tester.tap(find.text('Profile'));
    await tester.pumpAndSettle();
    expect(find.text('175'), findsOneWidget);
    expect(find.text('72.5'), findsOneWidget);
    expect(find.text('31'), findsOneWidget);
  });

  testWidgets('profile estimates muscle mass and restores measurements', (
    tester,
  ) async {
    final prefs = await preferences();
    await signIn(tester, prefs);
    expect(find.text('Profile icon'), findsOneWidget);

    final height = find.widgetWithText(TextFormField, 'Height (cm)');
    final weight = find.widgetWithText(TextFormField, 'Weight (kg)');
    await tester.ensureVisible(height);
    await tester.enterText(height, '175');
    await tester.enterText(weight, '72,5');
    await tester.pumpAndSettle();
    expect(find.text('19–34 kg'), findsOneWidget);

    final age = find.widgetWithText(TextFormField, 'Age (optional)');
    await tester.ensureVisible(age);
    await tester.enterText(age, '30');
    final sex = find.byWidgetPredicate(
      (widget) => widget is DropdownButtonFormField,
    );
    await tester.ensureVisible(sex);
    await tester.tap(sex);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Male').last);
    await tester.pumpAndSettle();
    expect(find.text('31–33 kg'), findsOneWidget);

    await tester.enterText(weight, '100');
    await tester.pumpAndSettle();
    expect(find.text('31–33 kg'), findsNothing);
    expect(find.text('This model uses a BMI below 30.'), findsOneWidget);
    await tester.enterText(weight, '72,5');
    await tester.ensureVisible(find.text('Save profile'));
    await tester.tap(find.text('Save profile'));
    await tester.pumpAndSettle();

    await tester.pumpWidget(const SizedBox.shrink());
    await signIn(tester, prefs);
    await tester.tap(find.text('Profile'));
    await tester.pumpAndSettle();
    expect(find.text('31–33 kg'), findsOneWidget);
  });

  testWidgets('the emoji and mood bubble open the saved mood picker', (
    tester,
  ) async {
    final prefs = await preferences();
    await signIn(tester, prefs);

    await tester.tap(find.text('Change emoji'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Fox'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('🦊'));
    await tester.pumpAndSettle();
    expect(find.text('Choose mood'), findsOneWidget);
    await tester.tap(find.text('Focused'));
    await tester.pumpAndSettle();
    expect(find.text('🦊'), findsOneWidget);
    expect(find.text('Mood · Focused'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await signIn(tester, prefs);
    expect(find.text('🦊'), findsOneWidget);
    await tester.tap(find.text('Mood · Focused'));
    await tester.pumpAndSettle();
    expect(find.text('Choose mood'), findsOneWidget);
    await tester.tap(find.text('No mood'));
    await tester.pumpAndSettle();
    expect(find.text('Set mood'), findsOneWidget);
    expect(find.text('🦊'), findsOneWidget);
  });

  testWidgets('profile reads a previously saved manual muscle measurement', (
    tester,
  ) async {
    final prefs = await preferences();
    await prefs.setString(
      'profile.v1',
      jsonEncode({'height': '180', 'weight': '80', 'muscle': '35'}),
    );
    await signIn(tester, prefs);
    await tester.tap(find.text('Profile'));
    await tester.pumpAndSettle();
    expect(find.text('35'), findsOneWidget);
    expect(find.text('21–36 kg'), findsOneWidget);
  });

  testWidgets('equipment starts empty and availability survives reopening', (
    tester,
  ) async {
    final prefs = await preferences();
    await signIn(tester, prefs);
    await tester.tap(find.text('Equipment'));
    await tester.pumpAndSettle();
    final dumbbells = find.widgetWithText(CheckboxListTile, 'Dumbbells');
    final preview = find.descendant(
      of: find.byTooltip('View Dumbbells details'),
      matching: find.byType(Image),
    );
    expect(preview, findsOneWidget);
    expect(tester.getSize(preview).shortestSide, greaterThanOrEqualTo(75));
    expect(tester.widget<CheckboxListTile>(dumbbells).value, isFalse);
    await tester.tap(dumbbells);
    await tester.pumpAndSettle();
    expect(tester.widget<CheckboxListTile>(dumbbells).value, isTrue);
    await tester.pumpWidget(const SizedBox.shrink());
    await signIn(tester, prefs);
    await tester.tap(find.text('Equipment'));
    await tester.pumpAndSettle();
    expect(tester.widget<CheckboxListTile>(dumbbells).value, isTrue);
  });

  testWidgets('logging out clears the session and keeps saved equipment', (
    tester,
  ) async {
    final prefs = await preferences();
    await signIn(tester, prefs);
    await tester.tap(find.text('Equipment'));
    await tester.pumpAndSettle();
    final dumbbells = find.widgetWithText(CheckboxListTile, 'Dumbbells');
    await tester.ensureVisible(dumbbells);
    await tester.tap(dumbbells);
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Open navigation menu'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Log out'));
    await tester.pumpAndSettle();
    expect(find.text('Sign in'), findsOneWidget);
    expect(find.byType(NavigationBar), findsNothing);
    expect(
      tester.state<NavigatorState>(find.byType(Navigator)).canPop(),
      isFalse,
    );
    expect(
      tester
          .widgetList<EditableText>(find.byType(EditableText))
          .map((field) => field.controller.text),
      everyElement(isEmpty),
    );

    await signIn(tester, prefs);
    await tester.tap(find.text('Equipment'));
    await tester.pumpAndSettle();
    expect(tester.widget<CheckboxListTile>(dumbbells).value, isTrue);
  });

  testWidgets('a swapped exercise crossfades without moving the other rows', (
    tester,
  ) async {
    final prefs = await preferences();
    tester.view.physicalSize = const Size(375, 880);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 1.35;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await signIn(tester, prefs);
    await tester.tap(find.text('Equipment'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(CheckboxListTile, 'Dumbbells'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Workout'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Chest'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Back'));
    await tester.pumpAndSettle();
    await _buildRoutine(tester);
    final swapButton = find.byTooltip('Swap Dumbbell floor press');
    await tester.ensureVisible(swapButton);
    await tester.pumpAndSettle();
    final outgoing = find.text('Dumbbell floor press');
    final unchanged = find.text('Dumbbell bent-over row');
    final newExercise = find.text('Knee push-up');
    final otherRow = tester.element(unchanged);
    final otherPosition = tester.getTopLeft(unchanged);
    final position = tester.state<ScrollableState>(_workoutScroll()).position;
    final offset = position.pixels;

    await tester.tap(swapButton);
    await tester.pumpAndSettle();
    await tester.tap(newExercise);

    final swapping = find.descendant(
      of: find.ancestor(of: outgoing, matching: find.byType(AnimatedSwitcher)),
      matching: newExercise,
    );
    for (var frame = 0; frame < 28 && swapping.evaluate().isEmpty; frame++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(swapping, findsOneWidget);
    expect(outgoing, findsOneWidget);
    expect(outgoing.hitTestable(), findsNothing);
    expect(tester.element(unchanged), same(otherRow));
    expect(tester.getTopLeft(unchanged), otherPosition);
    expect(position.pixels, offset);

    await tester.pumpAndSettle();
    expect(outgoing, findsNothing);
    expect(newExercise, findsOneWidget);
    expect(tester.getTopLeft(unchanged), otherPosition);
    expect(position.pixels, offset);
  });

  testWidgets(
    'a named machine stays in the inventory and enables matching exercises',
    (tester) async {
      final prefs = await preferences();
      tester.view.physicalSize = const Size(412, 880);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await signIn(tester, prefs);
      await tester.tap(find.text('Equipment'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Add equipment'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextFormField), 'Gym station A');
      await tester.tap(find.text('Inventory only'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Chest press machine').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Save equipment'));
      await tester.pumpAndSettle();
      expect(find.text('Gym station A'), findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
      await signIn(tester, prefs);
      await tester.tap(find.text('Equipment'));
      await tester.pumpAndSettle();
      expect(find.text('Gym station A'), findsOneWidget);
      await tester.tap(find.text('Workout'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Chest'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Back'));
      await tester.pumpAndSettle();
      await _buildRoutine(tester);
      expect(find.text('Machine chest press'), findsOneWidget);
      await tester.tap(find.text('Equipment'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Remove Gym station A'));
      await tester.pumpAndSettle();
      expect(find.text('Gym station A'), findsNothing);
    },
  );
}
