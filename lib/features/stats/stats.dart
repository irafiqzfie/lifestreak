import '../../core/day.dart';
import '../../core/progress.dart';

/// How far back the statistics look. They stop at yesterday, as today isn't
/// over and would only pull them down.
enum StatSpan {
  days30('30 days', 30),
  days90('90 days', 90),
  year('Year', 365),
  all('All', null);

  const StatSpan(this.tab, this.length);
  final String tab;
  final int? length;

  /// The first day looked at: not before the first habit.
  Day start(Day today, Day first) {
    final from = length == null ? first : today - length!;
    return from < first ? first : from;
  }
}

/// A stretch of days in the chart.
typedef Stretch = ({Day from, Day to, String name});

/// Cuts a span into bars: days, weeks, months or years, whichever leaves a
/// chart that can be read.
List<Stretch> stretches(StatSpan span, Day from, Day to) {
  final days = to.number - from.number + 1;
  Stretch stretch(Day a, Day b, [String? name]) {
    final first = a < from ? from : a, last = to < b ? to : b;
    return (
      from: first,
      to: last,
      name:
          name ??
          (first == last ? first.long : '${first.short} to ${last.short}'),
    );
  }

  if (days <= 31) {
    return [for (var d = from; d <= to; d += 1) stretch(d, d)];
  }
  if (days <= 120) {
    // Whole weeks counted back from the last day.
    final list = <Stretch>[];
    for (var end = to; from <= end; end -= 7) {
      list.insert(0, stretch(end - 6, end));
    }
    return list;
  }
  if (days <= 550) {
    return [
      for (
        var m = Day.of(from.year, from.month, 1);
        m <= to;
        m = Day.of(m.year, m.month + 1, 1)
      )
        stretch(
          m,
          Day.of(m.year, m.month + 1, 1) - 1,
          '${monthNames[m.month - 1]} ${m.year}',
        ),
    ];
  }
  return [
    for (var y = from.year; y <= to.year; y++)
      stretch(Day.of(y, 1, 1), Day.of(y, 12, 31), '$y'),
  ];
}

/// How each weekday went, 1 for Monday through 7 for Sunday. Null for a
/// weekday that hasn't been, or was always a rest day.
Map<int, double?> weekdayRates(Progress progress, Day from, Day to) {
  final done = List.filled(8, 0), all = List.filled(8, 0);
  for (var day = from; day <= to; day += 1) {
    done[day.weekday] += progress.doneOn(day);
    all[day.weekday] += progress.totalOn(day);
  }
  return {
    for (var w = 1; w <= 7; w++) w: all[w] == 0 ? null : done[w] / all[w],
  };
}

/// The best and the hardest weekday, or null when they're too close, or there
/// were too few weeks, to say.
({int best, int hardest})? weekdayExtremes(Map<int, double?> rates, int days) {
  final sorted = [
    for (final entry in rates.entries)
      if (entry.value != null) entry,
  ];
  if (days < 21 || sorted.length < 2) return null;
  sorted.sort((a, b) => b.value!.compareTo(a.value!));
  if (sorted.first.value! - sorted.last.value! < .1) return null;
  return (best: sorted.first.key, hardest: sorted.last.key);
}

/// The most done in one day, one calendar week and one calendar month, each
/// with the day it began. The earlier one stays when a later one is the same.
({(Day, int) day, (Day, int) week, (Day, int) month})? records(
  Progress progress, {
  required bool sunday,
}) {
  final first = progress.firstDay;
  if (first == null) return null;
  final weeks = <Day, int>{}, months = <Day, int>{};
  var best = (first, 0);
  for (var day = first; day <= progress.today; day += 1) {
    final done = progress.doneOn(day);
    if (done == 0) continue;
    if (done > best.$2) best = (day, done);
    final week = day.startOfWeek(sunday: sunday);
    final month = Day.of(day.year, day.month, 1);
    weeks[week] = (weeks[week] ?? 0) + done;
    months[month] = (months[month] ?? 0) + done;
  }
  if (best.$2 == 0) return null;
  (Day, int) most(Map<Day, int> all) {
    final top = all.entries.reduce((a, b) => b.value > a.value ? b : a);
    return (top.key, top.value);
  }

  return (day: best, week: most(weeks), month: most(months));
}
