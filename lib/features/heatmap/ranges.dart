import '../../core/day.dart';

/// The time views, with the days each one covers.
enum HeatRange {
  days90('90 days', 'Last 90 days'),
  week('Week', 'Last 7 days'),
  month('Month', 'This month'),
  quarter('Quarter', 'This quarter'),
  year('Year', 'This year');

  const HeatRange(this.tab, this.title);
  final String tab, title;

  Day start(Day today) => switch (this) {
    days90 => today - 89,
    week => today - 6,
    month => Day.of(today.year, today.month, 1),
    quarter => Day.of(today.year, (today.month - 1) ~/ 3 * 3 + 1, 1),
    year => Day.of(today.year, 1, 1),
  };
}

/// One grid of days. A null cell is an empty place.
class HeatBlock {
  const HeatBlock({
    required this.cells,
    required this.marks,
    this.byColumn = false,
  });
  final List<Day?> cells;

  /// Labels above the grid, by column.
  final Map<int, String> marks;

  /// Whether days run down each column rather than along each row.
  final bool byColumn;

  int get columns => byColumn ? (cells.length / 7).ceil() : 7;
  int get rows => byColumn ? 7 : (cells.length / 7).ceil();
}

List<HeatBlock> blocksFor(HeatRange range, Day today, {required bool sunday}) {
  switch (range) {
    case HeatRange.week:
      final days = [for (var d = today - 6; d <= today; d += 1) d];
      return [
        HeatBlock(
          cells: days,
          marks: {for (final (i, d) in days.indexed) i: d.weekdayShort},
        ),
      ];
    case HeatRange.days90:
      final first = range.start(today);
      final cells = <Day?>[];
      final marks = <int, String>{};
      final gridStart = first.startOfWeek(sunday: sunday);
      final gridEnd = today.startOfWeek(sunday: sunday) + 6;
      for (var d = gridStart; d <= gridEnd; d += 1) {
        if (d.dayOfMonth == 1 && first <= d && d <= today) {
          marks[cells.length ~/ 7] = _short(d.month);
        }
        cells.add(d < first ? null : d);
      }
      return [HeatBlock(cells: cells, marks: marks, byColumn: true)];
    case HeatRange.month:
      final start = Day.of(2024, 1, sunday ? 7 : 1); // a Sunday or a Monday
      return [
        HeatBlock(
          cells: _month(today.year, today.month, sunday),
          marks: {for (var i = 0; i < 7; i++) i: (start + i).weekdayShort},
        ),
      ];
    case HeatRange.quarter || HeatRange.year:
      final first = range.start(today).month;
      final months = range == HeatRange.year ? 12 : 3;
      return [
        for (var m = first; m < first + months; m++)
          HeatBlock(
            cells: _month(today.year, m, sunday),
            marks: {0: _short(m)},
          ),
      ];
  }
}

List<Day?> _month(int year, int month, bool sunday) {
  final first = Day.of(year, month, 1);
  final blanks = first.number - first.startOfWeek(sunday: sunday).number;
  return [
    for (var i = 0; i < blanks; i++) null,
    for (var d = first; d.month == month; d += 1) d,
  ];
}

String _short(int month) => monthNames[month - 1].substring(0, 3);
