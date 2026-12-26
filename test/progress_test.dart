import 'package:flutter_test/flutter_test.dart';
import 'package:lifestreak/core/day.dart';
import 'package:lifestreak/core/progress.dart';
import 'package:lifestreak/core/theme.dart';
import 'package:lifestreak/features/heatmap/ranges.dart';

final today = Day.of(2026, 12, 25);

Progress make(Map<String, List<int>> daysAgo, {int created = 400}) => Progress(
  today: today,
  logs: {
    for (final e in daysAgo.entries)
      e.key: {for (final d in e.value) today - d},
  },
  created: {for (final id in daysAgo.keys) id: today - created},
);

void main() {
  test('a daily score is the number of habits done', () {
    final p = make({
      'a': [0, 1],
      'b': [0],
    });
    expect(
      [p.doneOn(today), p.doneOn(today - 1), p.doneOn(today - 2)],
      [2, 1, 0],
    );
  });

  test('a weekly score covers exactly seven days', () {
    final p = make({
      'a': [0, 6, 7, 13, 14],
    });
    expect(p.weekScore, 2);
    expect(p.lastWeekScore, 2);
  });

  test('month, quarter and year scores follow the calendar', () {
    // 25 days back is 30 November, 86 is 30 September, 359 is 31 December 2025.
    final p = make({
      'a': [0, 24, 25, 85, 86, 358, 359],
    });
    expect(p.score(HeatRange.month.start(today), today), 2);
    expect(p.score(HeatRange.quarter.start(today), today), 4);
    expect(p.score(HeatRange.year.start(today), today), 6);
    expect(HeatRange.days90.start(today), today - 89);
  });

  group('streaks', () {
    test('count today once it is done', () {
      expect(
        make({
          'a': [0, 1, 2],
        }).habitStreak('a'),
        3,
      );
    });
    test('survive until today is over', () {
      expect(
        make({
          'a': [1, 2],
        }).habitStreak('a'),
        2,
      );
    });
    test('end after a missed day', () {
      final p = make({
        'a': [2, 3, 4],
      });
      expect(p.habitStreak('a'), 0);
      expect(p.bestHabitStreak('a'), 3);
    });
    test('of days need only one habit a day', () {
      final p = make({
        'a': [0, 2],
        'b': [1, 3],
      });
      expect(p.dayStreak, 4);
      expect(p.habitStreak('a'), 1);
      expect(p.bestDayStreak, 4);
    });
  });

  test('a new habit does not spoil earlier perfect days', () {
    final p = Progress(
      today: today,
      logs: {
        'old': {today - 5, today},
        'new': {},
      },
      created: {'old': today - 10, 'new': today},
    );
    expect(p.isPerfect(today - 5), isTrue);
    expect(p.isPerfect(today), isFalse);
    expect(p.isPerfect(today - 11), isFalse);
    expect(p.perfectDays(today - 20, today), 1);
  });

  test('perfect days in a row wait for today to end', () {
    final p = make({
      'a': [0, 1, 2, 3, 5],
      'b': [1, 2, 3, 5],
    });
    expect(p.isPerfect(today), isFalse);
    expect(p.perfectRun, 3);
  });

  test('days cross clock changes, leap days and year ends', () {
    expect((Day.of(2028, 2, 28) + 1).key, '2028-02-29');
    expect((Day.of(2026, 12, 31) + 1).key, '2027-01-01');
    expect((Day.of(2026, 3, 29) - 1).key, '2026-03-28');
    expect(Day.tryParse('2026-12-25'), today);
    expect(Day.tryParse('soon'), isNull);
  });

  test('heatmap shades: any progress shows, only a full day is darkest', () {
    expect(shadeFor(0, 6), 0);
    expect(shadeFor(1, 20), 1);
    expect(shadeFor(19, 20), 5);
    expect(shadeFor(1, 1), 6);
    expect(
      [for (var i = 0; i <= 6; i++) shadeFor(i, 6)],
      [0, 1, 2, 3, 4, 5, 6],
    );
  });

  for (final sunday in [false, true]) {
    test('each view shows its days once, sunday=$sunday', () {
      for (var t = today; t < today + 400; t += 1) {
        for (final range in HeatRange.values) {
          final blocks = blocksFor(range, t, sunday: sunday);
          final shown = [
            for (final b in blocks)
              for (final d in b.cells)
                if (d != null && d <= t) d,
          ];
          expect(shown.length, t.number - range.start(t).number + 1);
          expect(shown.toSet().length, shown.length);
          if (range == HeatRange.week) continue;
          for (final b in blocks) {
            for (final (i, d) in b.cells.indexed) {
              if (d != null) expect(d.weekday % 7, (i + (sunday ? 0 : 1)) % 7);
            }
          }
        }
      }
    });
  }
}
