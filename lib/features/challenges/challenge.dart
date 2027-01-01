import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/clock.dart';
import '../../core/day.dart';
import '../../core/progress.dart';
import '../habits/habits_controller.dart';
import '../moments/marks.dart';

/// What a challenge counts.
enum Goal { done, perfect, habit }

/// A number to reach within some days.
@immutable
class Challenge {
  const Challenge(
    this.start,
    this.length,
    this.goal,
    this.target, [
    this.habit = '',
  ]);

  final Day start;
  final int length, target;
  final Goal goal;

  /// The id of the habit, for [Goal.habit].
  final String habit;

  static const lengths = [7, 14, 30];

  Day get last => start + (length - 1);
  int dayNumber(Day today) =>
      (today.number - start.number + 1).clamp(1, length);
  int daysLeft(Day today) => (last.number - today.number + 1).clamp(0, length);

  int doneIn(Progress progress) => countIn(progress, goal, habit, start, last);

  static int countIn(
    Progress progress,
    Goal goal,
    String habit,
    Day from,
    Day to,
  ) => switch (goal) {
    Goal.done => progress.score(from, to),
    Goal.perfect => progress.perfectDays(from, to),
    Goal.habit => progress.habitDays(habit, from, to),
  };

  /// The most that can be reached from today on, leaving out rest days.
  static int most(Progress progress, Goal goal, String habit, int length) {
    var sum = 0;
    for (var i = 0; i < length; i++) {
      final planned = progress.plannedOn(
        progress.today + i,
        habit: goal == Goal.habit ? habit : null,
      );
      sum += goal == Goal.done ? planned : planned.clamp(0, 1);
    }
    return sum.clamp(1, 1000 * length);
  }

  /// A little more than in the days before, or a fair start without any.
  static int suggest(Progress progress, Goal goal, String habit, int length) {
    final today = progress.today;
    final before = countIn(progress, goal, habit, today - length, today - 1);
    final max = most(progress, goal, habit, length);
    final least = (max * (goal == Goal.perfect ? .3 : .5)).ceil();
    final more = goal == Goal.done ? (before * 1.1).ceil() : before + 1;
    return (more > least ? more : least).clamp(1, max);
  }

  String get text => '${start.key}/$length/${goal.name}/$target/$habit';

  static Challenge? parse(String? text) {
    final parts = (text ?? '').split('/');
    if (parts.length < 5) return null;
    final start = Day.tryParse(parts[0]);
    final length = int.tryParse(parts[1]);
    final goal = Goal.values.where((g) => g.name == parts[2]).firstOrNull;
    final target = int.tryParse(parts[3]);
    return start == null ||
            goal == null ||
            !lengths.contains(length) ||
            target == null ||
            target < 1
        ? null
        : Challenge(start, length!, goal, target, parts.skip(4).join('/'));
  }
}

/// My challenge, and how it stands.
typedef ChallengeState = ({
  Challenge challenge,

  /// What it asks for, such as "40 habits".
  String title,
  int done,
  bool isReached,

  /// Neither reached nor out of time.
  bool isOpen,
});

final challengeStateProvider = Provider<ChallengeState?>((ref) {
  final challenge = ref.watch(marksProvider.select((m) => m.challenge));
  if (challenge == null) return null;
  final progress = ref.watch(progressProvider);
  final done = challenge.doneIn(progress);
  final reached = done >= challenge.target;
  final n = challenge.target;
  return (
    challenge: challenge,
    title: switch (challenge.goal) {
      Goal.done => '$n ${n == 1 ? 'habit' : 'habits'} done',
      Goal.perfect => '$n perfect ${n == 1 ? 'day' : 'days'}',
      Goal.habit =>
        '${ref.watch(allHabitsProvider).habits.where((h) => h.id == challenge.habit).firstOrNull?.name ?? 'A habit you removed'}, '
            '$n ${n == 1 ? 'time' : 'times'}',
    },
    done: done,
    isReached: reached,
    isOpen: !reached && ref.watch(todayProvider) <= challenge.last,
  );
});
