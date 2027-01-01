import 'dart:math' as math;

import 'day.dart';
import 'plan.dart';

/// How many habits there were, and how many were done, on any day.
abstract interface class DayCounts {
  int doneOn(Day day);
  int totalOn(Day day);
}

/// What a day was to a habit, or to all of them together.
enum _Kind { done, missed, rest }

/// Every score and streak in the app, worked out from which habits were done
/// on which days, and on which days each of them counts.
///
/// A rest day, when a habit doesn't count or is paused, never breaks a streak
/// and never lowers a score. Doing the habit anyway counts as usual.
class Progress implements DayCounts {
  Progress({
    required this.today,
    required Map<String, Set<Day>> logs,
    required Map<String, Day> created,
    this._plans = const {},
  }) : _logs = logs {
    for (final entry in created.entries) {
      final days = logs[entry.key] ?? const <Day>{};
      // A habit counts from the day it was made, or earlier if it was logged.
      var start = entry.value;
      for (final day in days) {
        if (day < start) start = day;
        if (day <= today) _counts[day] = (_counts[day] ?? 0) + 1;
      }
      _starts[entry.key] = start;
      if (_firstDay == null || start < _firstDay!) _firstDay = start;
    }
    if (_firstDay case final first?) {
      _totals = List.filled(math.max(0, today.number - first.number + 1), 0);
      for (final MapEntry(key: id, value: start) in _starts.entries) {
        for (var day = start; day <= today; day += 1) {
          if (_kindFor(id, day) != _Kind.rest) {
            _totals[day.number - first.number]++;
          }
        }
      }
    }
  }

  final Day today;
  final Map<String, Set<Day>> _logs;
  final Map<String, HabitPlan> _plans;
  final Map<Day, int> _counts = {};
  final Map<String, Day> _starts = {};

  /// How many habits counted on each day from the first one on.
  List<int> _totals = const [];
  Day? _firstDay;

  /// The day the first habit began, or null with no habits.
  Day? get firstDay => _firstDay;

  /// Whether the habit [id] had begun by [day], and counted then.
  bool countsOn(String id, Day day) {
    final start = _starts[id];
    return start != null && start <= day && _kindFor(id, day) != _Kind.rest;
  }

  _Kind _kindFor(String id, Day day) => (_logs[id]?.contains(day) ?? false)
      ? _Kind.done
      : _plans[id]?.counts(day) ?? true
      ? _Kind.missed
      : _Kind.rest;

  _Kind _kindOf(Day day) => doneOn(day) > 0
      ? _Kind.done
      : totalOn(day) > 0
      ? _Kind.missed
      : _Kind.rest;

  /// Habits done on [day]. This is also the daily score.
  @override
  int doneOn(Day day) => _counts[day] ?? 0;

  /// Habits that counted on [day], with those done although they didn't.
  @override
  int totalOn(Day day) {
    final i = _firstDay == null ? -1 : day.number - _firstDay!.number;
    return i < 0 || i >= _totals.length ? 0 : _totals[i];
  }

  /// Whether there were habits by [day], but none of them counted then.
  bool isRest(Day day) =>
      _firstDay != null &&
      _firstDay! <= day &&
      day <= today &&
      totalOn(day) == 0;

  /// How many habits are meant to be done on [day], today or later. Only
  /// [habit] if it's given.
  int plannedOn(Day day, {String? habit}) => _starts.keys
      .where((id) => habit == null || id == habit)
      .where((id) => _plans[id]?.counts(day) ?? true)
      .length;

  /// How many times a habit could have been done from [from] to [to].
  int chances(Day from, Day to) {
    var sum = 0;
    for (var day = from; day <= to; day += 1) {
      sum += totalOn(day);
    }
    return sum;
  }

  /// The part of all chances that was taken, or null without any.
  double? rate(Day from, Day to) {
    final all = chances(from, to);
    return all == 0 ? null : score(from, to) / all;
  }

  bool isPerfect(Day day) => doneOn(day) > 0 && doneOn(day) == totalOn(day);

  /// The sum of daily scores from [from] to [to], both included.
  int score(Day from, Day to) {
    var sum = 0;
    for (var day = from; day <= to; day += 1) {
      sum += doneOn(day);
    }
    return sum;
  }

  int perfectDays(Day from, Day to) {
    var sum = 0;
    for (var day = from; day <= to; day += 1) {
      if (isPerfect(day)) sum++;
    }
    return sum;
  }

  /// Days with at least one habit done.
  int activeDays(Day from, Day to) {
    var sum = 0;
    for (var day = from; day <= to; day += 1) {
      if (doneOn(day) > 0) sum++;
    }
    return sum;
  }

  /// Days on which the habit [id] was done.
  int habitDays(String id, Day from, Day to) =>
      (_logs[id] ?? const <Day>{}).where((d) => from <= d && d <= to).length;

  int get weekScore => score(today - 6, today);
  int get lastWeekScore => score(today - 13, today - 7);

  /// Days in a row with at least one habit done. Rest days in between are
  /// passed over.
  int get dayStreak => _currentStreak(_firstDay, _kindOf);
  late final int bestDayStreak = _longestStreak(_firstDay, _kindOf);

  /// The last run of active days that is over, however short, with how many
  /// active [days] it had and which days were [missed] since.
  ({Day from, Day to, int days, List<Day> missed})? get endedStreak {
    final first = _firstDay;
    if (first == null) return null;
    var day = today;
    // Past the streak going on, if there is one.
    if (_kindOf(day) == _Kind.missed) day -= 1;
    while (first <= day && _kindOf(day) != _Kind.missed) {
      day -= 1;
    }
    final missed = <Day>[];
    while (first <= day && _kindOf(day) != _Kind.done) {
      if (_kindOf(day) == _Kind.missed) missed.add(day);
      day -= 1;
    }
    if (day < first) return null;
    final to = day;
    var from = day, days = 0;
    while (first <= day && _kindOf(day) != _Kind.missed) {
      if (_kindOf(day) == _Kind.done) {
        from = day;
        days++;
      }
      day -= 1;
    }
    return (from: from, to: to, days: days, missed: missed);
  }

  /// The last day that didn't break the streak: an active one or a rest day.
  Day? get lastKept {
    for (var day = today; (_firstDay ?? today + 1) <= day; day -= 1) {
      if (_kindOf(day) != _Kind.missed) return day;
    }
    return null;
  }

  /// Perfect days in a row.
  int get perfectRun => _currentStreak(
    _firstDay,
    (day) => isPerfect(day)
        ? _Kind.done
        : totalOn(day) > 0
        ? _Kind.missed
        : _Kind.rest,
  );

  int habitStreak(String id) =>
      _currentStreak(_starts[id], (day) => _kindFor(id, day));
  int bestHabitStreak(String id) =>
      _longestStreak(_starts[id], (day) => _kindFor(id, day));

  /// Today isn't over, so a streak only breaks once a whole day was missed.
  int _currentStreak(Day? first, _Kind Function(Day) kind) {
    if (first == null) return 0;
    var length = 0;
    for (var day = today; first <= day; day -= 1) {
      switch (kind(day)) {
        case _Kind.done:
          length++;
        case _Kind.missed when day != today:
          return length;
        case _:
      }
    }
    return length;
  }

  int _longestStreak(Day? first, _Kind Function(Day) kind) {
    if (first == null) return 0;
    var best = 0, run = 0;
    for (var day = first; day <= today; day += 1) {
      switch (kind(day)) {
        case _Kind.done:
          if (++run > best) best = run;
        case _Kind.missed:
          run = 0;
        case _Kind.rest:
      }
    }
    return best;
  }
}
