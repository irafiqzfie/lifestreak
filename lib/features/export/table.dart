import '../../core/day.dart';
import '../../core/progress.dart';
import '../habits/habits_controller.dart';

/// Every day since the first habit, as a table that any spreadsheet opens: a
/// row for each day, and a column for each habit with 1 for done and 0 for not
/// done. A habit's column is empty before it began and on its rest days.
String habitTable(HabitsState state, Progress progress, Set<Day> meaningful) {
  final first = progress.firstDay;
  final rows = <List<Object>>[
    [
      'Date',
      'Weekday',
      for (final habit in state.habits) _plain(habit.name),
      'Habits done',
      'Habits in all',
      'Perfect day',
      'Meaningful day',
    ],
    if (first != null)
      for (var day = first; day <= progress.today; day += 1)
        [
          day.key,
          weekdayNames[day.weekday - 1],
          for (final habit in state.habits)
            state.isDone(habit.id, day)
                ? 1
                : progress.countsOn(habit.id, day)
                ? 0
                : '',
          progress.doneOn(day),
          progress.totalOn(day),
          progress.isPerfect(day) ? 1 : 0,
          meaningful.contains(day) ? 1 : 0,
        ],
  ];
  // The mark in front tells Excel that names can hold any letters.
  return '\uFEFF${[for (final row in rows) '${row.map(_cell).join(',')}\r\n'].join()}';
}

/// Spreadsheets run text that starts like this as a formula, and a friend can
/// name a shared habit.
String _plain(String name) =>
    RegExp(r'^\s*[=+\-@\t\r]').hasMatch(name) ? "'$name" : name;

String _cell(Object value) {
  final text = '$value';
  return RegExp('[",\r\n]').hasMatch(text)
      ? '"${text.replaceAll('"', '""')}"'
      : text;
}
