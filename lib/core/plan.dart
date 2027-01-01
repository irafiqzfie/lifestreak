import 'package:flutter/foundation.dart';

import 'day.dart';

/// On which days of the week a habit counts, and since when. Every change
/// only holds from its own day on, so days that have passed keep their score.
/// A paused habit counts on no day at all.
@immutable
class HabitPlan {
  const HabitPlan._(this._changes);

  /// [days] from the very beginning.
  factory HabitPlan.of(int days) =>
      days == all ? everyDay : HabitPlan._([(const Day(0), days)]);

  static const everyDay = HabitPlan._([]);

  /// Days of the week are kept as a sum: 1 for Monday, 2 for Tuesday, 4 for
  /// Wednesday and so on, up to 64 for Sunday.
  static const all = 127;
  static int bit(int weekday) => 1 << (weekday - 1);

  /// From which day on which days count, earliest first. The last one of a
  /// day wins.
  final List<(Day, int)> _changes;

  int _daysOn(Day day) {
    for (final (from, days) in _changes.reversed) {
      if (from <= day) return days;
    }
    return all;
  }

  /// Whether the habit is meant to be done on [day].
  bool counts(Day day) => _daysOn(day) & bit(day.weekday) != 0;

  bool isPausedOn(Day day) => _daysOn(day) == 0;
  bool get isPaused => _changes.isNotEmpty && _changes.last.$2 == 0;

  /// The first day of the pause going on.
  Day? get pausedSince => isPaused ? _changes.last.$1 : null;

  /// The days it counts on now, or will again after the pause.
  int get days =>
      _changes.reversed.where((change) => change.$2 != 0).firstOrNull?.$2 ??
      all;

  /// The next day after [day] on which it counts, or null while paused.
  Day? nextAfter(Day day) {
    for (var next = day + 1; next <= day + 7; next += 1) {
      if (counts(next)) return next;
    }
    return null;
  }

  Iterable<(Day, int)> _before(Day day) =>
      _changes.where((change) => change.$1 < day);

  HabitPlan _with(Iterable<(Day, int)> before, List<(Day, int)> then) {
    final list = <(Day, int)>[];
    for (final change in [...before, ...then]) {
      // Nothing new.
      if (change.$2 == (list.isEmpty ? all : list.last.$2)) continue;
      list.add(change);
    }
    return list.isEmpty ? everyDay : HabitPlan._(List.unmodifiable(list));
  }

  /// Counts on other days from [today] on. A pause goes on.
  HabitPlan withDays(int days, Day today) {
    if (!isPaused) return _with(_before(today), [(today, days)]);
    final since = pausedSince!;
    // As if the days had changed just before the pause began.
    return _with(_before(since), [(since, days), (since, 0)]);
  }

  HabitPlan pausedFrom(Day today) => isPaused
      ? this
      : _with(_changes.where((change) => change.$1 <= today), [(today, 0)]);

  HabitPlan resumedFrom(Day today) => !isPaused
      ? this
      : _with(
          _changes.where((c) => c.$1 < today || c.$1 == today && c.$2 != 0),
          [(today, days)],
        );

  /// The saved form, such as "1970-01-01:21,2027-01-05:0".
  String get text =>
      [for (final (from, days) in _changes) '${from.key}:$days'].join(',');

  static HabitPlan parse(String? text) {
    final list = <(Day, int)>[];
    for (final part in (text ?? '').split(',')) {
      if (part.split(':') case [final from, final days]) {
        final day = Day.tryParse(from), n = int.tryParse(days);
        if (day != null && n != null && n >= 0 && n <= all) list.add((day, n));
      }
    }
    return list.isEmpty ? everyDay : HabitPlan._(List.unmodifiable(list));
  }

  @override
  bool operator ==(Object other) => other is HabitPlan && other.text == text;
  @override
  int get hashCode => text.hashCode;
}

/// "Every day", "Weekends", or "Mon, Wed and Fri".
String describeDays(int days) {
  switch (days) {
    case HabitPlan.all:
      return 'Every day';
    case 31:
      return 'Weekdays';
    case 96:
      return 'Weekends';
  }
  final on = [
    for (var w = 1; w <= 7; w++)
      if (days & HabitPlan.bit(w) != 0) w,
  ];
  if (on.length == 1) return '${weekdayNames[on.single - 1]}s';
  final names = [for (final w in on) weekdayNames[w - 1].substring(0, 3)];
  return '${names.take(names.length - 1).join(', ')} and ${names.last}';
}
