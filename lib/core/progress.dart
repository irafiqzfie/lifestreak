import 'day.dart';

/// How many habits there were, and how many were done, on any day.
abstract interface class DayCounts {
  int doneOn(Day day);
  int totalOn(Day day);
}

/// Every score and streak in the app, worked out from which habits were done
/// on which days.
class Progress implements DayCounts {
  Progress({
    required this.today,
    required Map<String, Set<Day>> logs,
    required Map<String, Day> created,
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
  }

  final Day today;
  final Map<String, Set<Day>> _logs;
  final Map<Day, int> _counts = {};
  final Map<String, Day> _starts = {};
  Day? _firstDay;

  /// The day the first habit began, or null with no habits.
  Day? get firstDay => _firstDay;

  /// The day the habit [id] began, or null if there's no such habit.
  Day? startOf(String id) => _starts[id];

  /// Habits done on [day]. This is also the daily score.
  @override
  int doneOn(Day day) => _counts[day] ?? 0;

  /// Habits that existed on [day].
  @override
  int totalOn(Day day) => _starts.values.where((start) => start <= day).length;

  /// How many times a habit could have been done from [from] to [to].
  int chances(Day from, Day to) {
    var sum = 0;
    for (final start in _starts.values) {
      final first = start < from ? from : start;
      if (first <= to) sum += to.number - first.number + 1;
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

  /// Days in a row with at least one habit done.
  int get dayStreak => _currentStreak((day) => doneOn(day) > 0);
  int get bestDayStreak => _longestStreak(_counts.keys);

  /// The last run of active days that is over, however short.
  ({Day from, Day to})? get endedStreak {
    final first = _firstDay;
    if (first == null) return null;
    bool active(Day day) => doneOn(day) > 0;
    var day = active(today) ? today : today - 1;
    while (active(day)) {
      day -= 1;
    }
    while (first <= day && !active(day)) {
      day -= 1;
    }
    if (day < first) return null;
    final to = day;
    while (active(day)) {
      day -= 1;
    }
    return (from: day + 1, to: to);
  }

  /// Perfect days in a row.
  int get perfectRun => _currentStreak(isPerfect);

  int habitStreak(String id) =>
      _currentStreak((_logs[id] ?? const <Day>{}).contains);
  int bestHabitStreak(String id) =>
      _longestStreak((_logs[id] ?? const <Day>{}).where((d) => d <= today));

  /// Today isn't over, so a streak only breaks once a whole day was missed.
  int _currentStreak(bool Function(Day) active) {
    var day = active(today) ? today : today - 1;
    var length = 0;
    while (active(day)) {
      length++;
      day -= 1;
    }
    return length;
  }

  static int _longestStreak(Iterable<Day> days) {
    final sorted = days.map((d) => d.number).toList()..sort();
    var best = 0, run = 0;
    int? previous;
    for (final day in sorted) {
      run = previous != null && day == previous + 1 ? run + 1 : 1;
      if (run > best) best = run;
      previous = day;
    }
    return best;
  }
}
