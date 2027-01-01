import 'package:flutter_test/flutter_test.dart';
import 'package:lifestreak/core/day.dart';
import 'package:lifestreak/core/progress.dart';
import 'package:lifestreak/core/store.dart';
import 'package:lifestreak/features/moments/daily_message.dart';
import 'package:lifestreak/features/moments/marks.dart';
import 'package:material_ui/material_ui.dart';

import 'app_test.dart' as app show now;
import 'app_test.dart' hide main, now;

final today = Day.of(2026, 12, 25); // a Friday

/// One habit, done on the days this many days ago.
Store did(Iterable<int> ago, {Map<String, Object> more = const {}}) =>
    MemoryStore({
      'habit_list': '[{"id":"h","name":"Read","created":"2026-10-01"}]',
      for (final n in ago) 'habit_log_h_${(today - n).key}': true,
      ...more,
    });

Progress progress(Iterable<int> ago) => Progress(
  today: today,
  logs: {
    'h': {for (final n in ago) today - n},
  },
  created: {'h': Day.of(2026, 10, 1)},
);

Iterable<int> days(int from, int to) => [for (var n = from; n <= to; n++) n];

void main() {
  setUp(() => app.now = DateTime(2026, 12, 25, 9));

  test('the last streak that ended', () {
    expect(progress([]).endedStreak, isNull);
    expect(progress(days(0, 5)).endedStreak, isNull);
    expect(progress(days(1, 5)).endedStreak, isNull); // today isn't over
    var ended = progress(days(2, 5)).endedStreak!;
    expect((ended.from, ended.to, ended.days), (today - 5, today - 2, 4));
    expect(ended.missed, [today - 1]);
    ended = progress([0, ...days(4, 9), ...days(20, 30)]).endedStreak!;
    expect((ended.from, ended.to, ended.days), (today - 9, today - 4, 6));
    expect(ended.missed, [today - 1, today - 2, today - 3]);
  });

  test('one message a day, only after a tick', () {
    expect(dailyMessage(progress([1, 2])), isNull);
    final message = dailyMessage(progress([0, 1]));
    expect(message, isNotNull);
    expect(dailyMessage(progress([0, 1, 5, 9])), message);
    expect(dailyMessage(progress([0, 4])), isNot(message));
    // The very first tick, long after the habit was made.
    expect(dailyMessage(progress([0])), startsWith('That’s a start'));
  });

  test('a round knows its days', () {
    final round = Round(today - 6, 7);
    expect(round.last, today);
    expect(round.dayNumber(today), 7);
    expect(round.isOver(today), isFalse);
    expect(round.isOver(today + 1), isTrue);
  });

  testWidgets('the week is offered once, and can be found again', (
    tester,
  ) async {
    // Last week ran from the 14th to the 20th.
    final store = did(days(0, 8));
    await open(tester, store);
    expect(find.text('Your last week'), findsOne);
    expect(find.text('4 habits done, 4 perfect days'), findsOne);
    await tester.tap(find.text('Your last week'));
    await tester.pumpAndSettle();
    expect(find.text('14 December to 20 December'), findsOne);
    expect(find.text('habits done, 4 more than the week before'), findsOne);
    await scrollTo(tester, 'On to this week');
    await tester.tap(find.text('On to this week'));
    await tester.pumpAndSettle();
    expect(find.text('Your last week'), findsNothing);
    await open(tester, store);
    expect(find.text('Your last week'), findsNothing);
    await tester.tap(find.text('Your week'));
    await tester.pumpAndSettle();
    await scrollTo(tester, 'Last week');
    expect(find.text('Last week'), findsOne);

    // The next week is offered again.
    app.now = DateTime(2026, 12, 28, 9);
    await store.write('habit_log_h_2026-12-26', true);
    await store.write('habit_log_h_2026-12-27', true);
    await open(tester, store);
    expect(find.text('Your last week'), findsOne);
  });

  testWidgets('a round starts, finishes and starts again', (tester) async {
    final store = did([], more: {'marks': '{"review":"2026-12-14"}'});
    await open(tester, store);
    await tester.tap(find.text('Your week'));
    await tester.pumpAndSettle();
    await scrollTo(tester, 'Round');
    await tester.tap(find.text('Round'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('14 days'));
    await tester.tap(find.text('7 days'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Start a 7-day round'));
    await tester.pumpAndSettle();
    await tester.drag(find.byType(ListView).last, const Offset(0, 900));
    await tester.pumpAndSettle();
    await tester.tap(label('Back'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Read'));
    await tester.pumpAndSettle(const Duration(seconds: 1));
    await tester.tapAt(const Offset(195, 60)); // the perfect day
    await tester.pumpAndSettle();
    await scrollTo(tester, '7-day round');
    expect(label('Round, day 1 of 7'), findsOne);

    app.now = DateTime(2027, 1, 1, 9);
    await store.write(
      'marks',
      '{"round":"2026-12-25/7","review":"2026-12-21"}',
    );
    await open(tester, store);
    expect(find.text('7-day round'), findsNothing);
    await tester.tap(find.text('You finished a 7-day round'));
    await tester.pumpAndSettle();
    expect(find.text('1 of 7'), findsOne);
    await scrollTo(tester, 'Start a 7-day round');
    await tester.tap(find.text('Start a 7-day round'));
    await tester.pumpAndSettle();
    expect(find.text('You finished a 7-day round'), findsNothing);
    await scrollTo(tester, '7-day round');
    expect(label('Round, day 1 of 7'), findsOne);
  });

  testWidgets('a streak that ended is closed once', (tester) async {
    final store = did(days(3, 12));
    await open(tester, store);
    await tester.tap(find.text('Your 10-day streak ended'));
    await tester.pumpAndSettle();
    expect(find.text('13 December to 22 December'), findsOne);
    expect(find.textContaining('Bronze badge stays'), findsOne);
    expect(find.text('I just forgot to tick yesterday'), findsNothing);
    await scrollTo(tester, 'Close this streak');
    await tester.tap(find.text('Close this streak'));
    await tester.pumpAndSettle();
    expect(find.text('Your 10-day streak ended'), findsNothing);
    await open(tester, store);
    expect(find.text('Your 10-day streak ended'), findsNothing);
  });

  testWidgets('a forgotten tick brings the streak back', (tester) async {
    await open(tester, did(days(2, 6)));
    await tester.tap(find.text('Your 5-day streak ended'));
    await tester.pumpAndSettle();
    await scrollTo(tester, 'I just forgot to tick yesterday');
    await tester.tap(find.text('I just forgot to tick yesterday'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Read'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();
    expect(find.text('6 days, and still going'), findsOne);
    await tester.tap(find.text('Carry on'));
    await tester.pumpAndSettle();
    expect(find.text('Your 5-day streak ended'), findsNothing);
  });

  testWidgets('a day can be marked as meaningful', (tester) async {
    final store = did(days(0, 3));
    await open(tester, store);
    await tester.tap(label('Heatmap'));
    await tester.pumpAndSettle();
    await tester.tap(label('Meaningful day'));
    await tester.pumpAndSettle();
    expect(find.textContaining(', meaningful'), findsOne);
    expect(
      find.semantics.byLabel(RegExp('25 December.*, meaningful')),
      findsOne,
    );
    for (final tab in ['Week', 'Month', 'Quarter', 'Year']) {
      await tester.tap(label(tab).hitTestable());
      await tester.pumpAndSettle();
    }
    await open(tester, store);
    await tester.tap(label('Heatmap'));
    await tester.pumpAndSettle();
    await tester.tap(label('Meaningful day'));
    await tester.pumpAndSettle();
    expect(find.textContaining(', meaningful'), findsNothing);
  });

  for (final scale in [1.0, 2.0]) {
    testWidgets('small phone, text at ${scale}x, no overflow', (tester) async {
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      Future<void> small(Store store) async {
        await open(tester, store);
        tester.view.physicalSize = const Size(320, 568) * 3;
        await tester.pumpAndSettle();
      }

      for (final (text, store) in [
        ('Your 9-day streak ended', did(days(2, 10))),
        ('Your last week', did(days(0, 10))),
        (
          'You finished a 30-day round',
          did(days(0, 40), more: {'marks': '{"round":"2026-11-20/30"}'}),
        ),
        (
          '30-day round',
          did(days(0, 9), more: {'marks': '{"round":"2026-12-20/30"}'}),
        ),
      ]) {
        await small(store);
        await tester.dragUntilVisible(
          find.text(text),
          find.byType(ListView).hitTestable().first,
          const Offset(0, -100),
        );
        await tester.ensureVisible(find.text(text));
        await tester.pumpAndSettle();
        await tester.tap(find.text(text));
        await tester.pumpAndSettle();
        await tester.drag(
          find.byType(ListView).hitTestable().first,
          const Offset(0, -2000),
        );
        await tester.pumpAndSettle();
      }
    });
  }
}
