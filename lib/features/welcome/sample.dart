import 'dart:math';

import '../../core/day.dart';
import '../challenges/challenge.dart';
import '../habits/habit.dart';
import '../habits/habits_controller.dart';
import '../moments/marks.dart';

/// A round that has just begun, and some meaningful days.
Future<void> addSampleMarks(MarksController marks, Day today) async {
  await marks.startRound(today - 4, 14);
  await marks.startChallenge(Challenge(today - 9, 14, Goal.done, 90));
  for (final ago in const [3, 12, 26, 47, 71]) {
    await marks.toggleMeaningful(today - ago);
  }
}

/// Six made-up habits with a year of history, for looking around.
HabitsState sampleHabits(Day today) {
  final random = Random(8);
  const habits = [
    // name, icon, current streak, usual chance of being done
    ('Morning run', 'run', 11, .55),
    ('Read 20 pages', 'book', 33, .7),
    ('Meditate', 'leaf', 20, .6),
    ('Evening walk', 'walk', 6, .6),
    ('No sugar', 'heart', 5, .45),
    ('Cook dinner', 'pot', 9, .6),
  ];
  final created = today - 340;
  final logs = <String, Set<Day>>{};
  for (final (i, (_, _, streak, chance)) in habits.indexed) {
    logs['sample_$i'] = {
      // The first four are already done today.
      if (i < 4) today,
      for (var ago = 1; ago <= 340; ago++)
        if (ago <= (i < 4 ? streak - 1 : streak) ||
            (ago > (i < 4 ? streak : streak + 1) &&
                random.nextDouble() < (ago < 200 ? chance : chance - .15)))
          today - ago,
    };
  }
  return HabitsState(
    habits: [
      for (final (i, (name, icon, _, _)) in habits.indexed)
        Habit(id: 'sample_$i', name: name, icon: icon, created: created),
    ],
    logs: logs,
  );
}
