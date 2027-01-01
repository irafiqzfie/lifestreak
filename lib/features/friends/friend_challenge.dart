import 'package:flutter/foundation.dart';

import '../../core/day.dart';
import 'friend.dart';

/// Who does the most, or a number to reach together.
enum Contest {
  done('Most habits done'),
  perfect('Most perfect days'),
  together('Reach a number together');

  const Contest(this.title);
  final String title;
}

/// A challenge between two friends. It only counts what they can already see
/// of each other.
@immutable
class FriendChallenge {
  const FriendChallenge({
    required this.contest,
    required this.length,
    required this.by,
    this.target = 0,
    this.start,
  });

  final Contest contest;
  final int length;

  /// What to reach, for [Contest.together]. Otherwise 0.
  final int target;

  /// The account that asked.
  final String by;

  /// The day the other person said yes, or null until then.
  final Day? start;

  static const lengths = [7, 14, 30];

  /// How long a finished one stays on the Friends page.
  static const _shown = 7;

  Day? get last => start == null ? null : start! + (length - 1);
  bool isOn(Day today) => start != null && today <= last!;
  bool isOver(Day today) => start != null && today > last!;
  bool isRecent(Day today) =>
      isOn(today) || start != null && today <= last! + _shown;
  int daysLeft(Day today) => (last!.number - today.number + 1).clamp(0, length);

  int scoreOf(Totals? totals) => totals == null || start == null
      ? 0
      : contest == Contest.perfect
      ? totals.perfectDays(start!, last!)
      : totals.score(start!, last!);

  String get title =>
      contest == Contest.together ? '$target habits together' : contest.title;

  FriendChallenge begin(Day day) => FriendChallenge(
    contest: contest,
    length: length,
    target: target,
    by: by,
    start: day,
  );

  Map<String, Object> toJson() => {
    'contest': contest.name,
    'length': length,
    'target': target,
    'by': by,
    'start': start?.key ?? '',
  };

  static FriendChallenge? fromJson(Object? json) {
    if (json case {
      'contest': String name,
      'length': int length,
      'target': int target,
      'by': String by,
      'start': String start,
    }) {
      final contest = Contest.values.where((c) => c.name == name).firstOrNull;
      if (contest == null || !lengths.contains(length)) return null;
      if (contest == Contest.together && target < 1) return null;
      return FriendChallenge(
        contest: contest,
        length: length,
        target: target,
        by: by,
        start: Day.tryParse(start),
      );
    }
    return null;
  }
}
