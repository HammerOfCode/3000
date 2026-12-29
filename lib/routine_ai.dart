import 'dart:convert';

import 'equipment_page.dart';
import 'routine.dart';

abstract interface class RoutineAi {
  bool get supported;
  Future<bool> hasModel();
  Future<void> downloadModel(void Function(double) onProgress);
  Future<String> generate(String prompt);
}

Future<List<RoutineItem>?> chooseAiRoutine({
  required List<RoutineItem> baseline,
  required Set<Equipment> available,
  required Experience experience,
  required int minutes,
  required Future<String> Function(String prompt) generate,
}) async {
  final movements = baseline.map((item) => item.movement).toSet().toList();
  final options = [
    for (final movement in movements)
      movement.options
          .where((exercise) => exercise.isAvailable(available))
          .toList(),
  ];
  // Reuse each option list when a movement appears in multiple slots.
  final slotGroups = [
    for (final item in baseline) movements.indexOf(item.movement),
  ];
  final groups = [
    for (final (index, choices) in options.indexed)
      [
        movements[index].area.label,
        [for (final exercise in choices) exercise.name],
      ],
  ];
  final response = (await generate(
    'Choose exercises for a ${experience.label} workout of up to $minutes '
    'minutes. Select one option for each of the ${baseline.length} '
    'slots. Use a different exercise for each slot. '
    'Prefer exercises that suit the experience level and use available '
    'equipment where useful. Return only a JSON object with the key "choices". '
    'Its value must be an array of exactly ${baseline.length} integers. Each '
    'integer is the 1-based option number in the corresponding slot group. '
    'Groups in 1-based order (area, options): ${jsonEncode(groups)}. '
    'Group numbers for the slots in order: '
    '${jsonEncode(slotGroups.map((group) => group + 1).toList())}',
  )).trim();
  final fenced = RegExp(
    r'^\x60{3}(?:json)?\s*([\s\S]*?)\s*\x60{3}$',
  ).firstMatch(response);
  final Object? decoded;
  try {
    decoded = jsonDecode(fenced?.group(1) ?? response);
  } on FormatException {
    return null;
  }
  if (decoded is! Map<String, dynamic> || decoded.length != 1) return null;
  final picks = decoded['choices'];
  if (picks is! List || picks.length != baseline.length) return null;

  final routine = <RoutineItem>[];
  final usedExercises = <String>{};
  for (final (index, choice) in picks.indexed) {
    final choices = options[slotGroups[index]];
    if (choice is! int || choice < 1 || choice > choices.length) {
      return null;
    }
    final exercise = choices[choice - 1];
    if (!usedExercises.add(exercise.name)) return null;
    routine.add(RoutineItem(baseline[index].movement, exercise));
  }
  return routine;
}
