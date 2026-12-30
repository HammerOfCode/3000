import 'package:flutter_test/flutter_test.dart';
import 'package:gym_ready/equipment_page.dart';
import 'package:gym_ready/routine.dart';

void main() {
  test('each selected area is covered at every level and time limit', () {
    const selections = [
      {BodyArea.chest, BodyArea.back},
      {BodyArea.legs, BodyArea.arms, BodyArea.core},
      {BodyArea.chest, BodyArea.back, BodyArea.shoulders, BodyArea.arms},
      fullBodyAreas,
    ];
    for (final areas in selections) {
      for (final level in Experience.values) {
        for (final minutes in routineTimeLimits) {
          final routine = buildRoutine(
            areas: areas,
            available: {},
            minutes: minutes,
            experience: level,
          );
          expect(routine.map((item) => item.movement.area).toSet(), areas);
          for (final item in routine) {
            expect(item.exercise.equipment, isEmpty);
          }
        }
      }
    }
  });

  test('generator rejects selections outside the two to four area limit', () {
    for (final areas in [
      <BodyArea>{},
      {BodyArea.chest},
      {...fullBodyAreas, BodyArea.arms},
    ]) {
      expect(
        () => buildRoutine(
          areas: areas,
          available: {},
          minutes: 25,
          experience: Experience.beginner,
        ),
        throwsArgumentError,
      );
    }
  });

  test('equipment requiring two items checks both before recommending it', () {
    List<RoutineItem> chest(Set<Equipment> available) => buildRoutine(
      areas: {BodyArea.chest, BodyArea.core},
      available: available,
      minutes: 15,
      experience: Experience.beginner,
    );
    expect(
      chest({Equipment.dumbbells}).first.exercise.name,
      'Dumbbell floor press',
    );
    expect(
      chest({Equipment.dumbbells, Equipment.bench}).first.exercise.name,
      'Dumbbell bench press',
    );
    expect(
      chest({Equipment.chestPress}).first.exercise.name,
      'Machine chest press',
    );
  });

  test('longer full-body routines include more exercises', () {
    List<RoutineItem> fullBody(int minutes) => buildRoutine(
      areas: fullBodyAreas,
      available: {},
      minutes: minutes,
      experience: Experience.beginner,
    );
    expect(fullBody(15).length, lessThan(fullBody(25).length));
    expect(fullBody(25).length, lessThan(fullBody(40).length));
  });

  test(
    'exercise counts respect the session caps and cover each target area',
    () {
      for (final (minutes, cap) in const [
        (15, 4),
        (25, 6),
        (40, 8),
        (60, 10),
        (120, 12),
      ]) {
        List<RoutineItem> fullBody(int requested) => buildRoutine(
          areas: fullBodyAreas,
          available: Equipment.values.toSet(),
          minutes: minutes,
          experience: Experience.beginner,
          exerciseCount: requested,
        );
        expect(fullBody(100), hasLength(cap));
        final short = fullBody(1);
        expect(short, hasLength(fullBodyAreas.length));
        expect(short.map((item) => item.movement.area).toSet(), fullBodyAreas);
      }
    },
  );

  test('longer targeted routines adjust their training volume', () {
    for (final experience in Experience.values) {
      final volumes = [
        for (final minutes in [15, 25, 40])
          setsPerExercise(minutes, experience, areaCount: 2),
      ];
      expect(volumes, [2, 3, 4]);
    }
  });

  test('hour and two-hour plans add available exercises within budget', () {
    for (final level in Experience.values) {
      var lastLength = 0;
      for (final minutes in [40, 60, 120]) {
        final routine = buildRoutine(
          areas: fullBodyAreas,
          available: const {},
          minutes: minutes,
          experience: level,
        );
        expect(routine.length, greaterThan(lastLength));
        lastLength = routine.length;
        expect(
          routine.map((item) => item.exercise.name).toSet(),
          hasLength(lastLength),
        );
        expect(
          lastLength *
              secondsPerExercise(
                minutes,
                level,
                areaCount: fullBodyAreas.length,
              ),
          lessThanOrEqualTo(minutes * 60),
        );
      }
    }
  });

  test('every movement has a bodyweight alternative', () {
    for (final movement in movements) {
      final bodyweightOptions = movement.options.where(
        (exercise) => exercise.isAvailable({}),
      );
      expect(
        bodyweightOptions.length,
        greaterThanOrEqualTo(2),
        reason: movement.options.first.name,
      );
    }
  });

  test('new catalog machines affect matching workout recommendations', () {
    const machines = {Equipment.hackSquat, Equipment.abCrunch};
    final routine = buildRoutine(
      areas: {BodyArea.legs, BodyArea.core},
      available: machines,
      minutes: 15,
      experience: Experience.beginner,
    );
    expect(
      routine.map((item) => item.exercise.name),
      containsAll(['Hack squat', 'Machine ab crunch']),
    );
    expect(
      routine.every((item) => item.exercise.isAvailable(machines)),
      isTrue,
    );
  });
}
