import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lifestreak/core/clock.dart';
import 'package:lifestreak/core/day.dart';
import 'package:lifestreak/core/progress.dart';
import 'package:lifestreak/core/store.dart';
import 'package:lifestreak/features/account/account_service.dart';
import 'package:lifestreak/features/challenges/challenge.dart';
import 'package:lifestreak/features/export/exporter.dart';
import 'package:lifestreak/features/export/table.dart';
import 'package:lifestreak/features/habits/habit.dart';
import 'package:lifestreak/features/habits/habits_controller.dart';
import 'package:lifestreak/features/pro/shop.dart';
import 'package:lifestreak/features/reminders/reminder_service.dart';
import 'package:lifestreak/features/settings/settings_page.dart';
import 'package:lifestreak/features/stats/stats.dart';
import 'package:lifestreak/features/titles/titles.dart';
import 'package:lifestreak/main.dart';
import 'package:material_ui/material_ui.dart';

import 'app_test.dart' as app show now;
import 'app_test.dart' hide main, now;
import 'moments_test.dart' hide main;

class FakeExporter implements Exporter {
  String? name, text;
  bool fails = false;
  @override
  Future<String?> give(String name, String text, Rect from) async {
    if (fails) throw StateError('no');
    this.name = name;
    this.text = text;
    return null;
  }
}

/// Past the look-backs, so they don't take the card on Today.
const quiet = '"review":"2026-12-14"';

Future<void> tapText(WidgetTester tester, String text) async {
  await scrollTo(tester, text);
  await tester.tap(find.text(text).hitTestable().last);
  await tester.pumpAndSettle();
}

void main() {
  setUp(() => app.now = DateTime(2026, 12, 25, 9));

  test('rates leave out the time before a habit began', () {
    final p = progress(days(1, 10));
    expect(p.chances(today - 9, today), 10);
    expect(p.rate(today - 20, today - 1), 10 / 20);
    expect(p.rate(Day.of(2026, 9, 1), Day.of(2026, 9, 30)), isNull);
    expect(p.chances(Day.of(2026, 9, 1), Day.of(2026, 10, 3)), 3);
  });

  test('bars cover the whole span without gaps or overlap', () {
    for (final (from, bars) in [
      (today - 30, 30),
      (today - 90, 13),
      (today - 365, 13),
      (Day.of(2024, 3, 9), 3),
    ]) {
      final all = stretches(StatSpan.all, from, today - 1);
      expect(all.length, bars);
      expect(all.first.from, from);
      expect(all.last.to, today - 1);
      for (var i = 1; i < all.length; i++) {
        expect(all[i].from, all[i - 1].to + 1);
      }
    }
  });

  test('weekdays and records', () {
    // Every Saturday and Sunday for eight weeks, and no other day.
    final p = progress([
      for (final n in days(1, 56))
        if ((today - n).weekday > 5) n,
    ]);
    final rates = weekdayRates(p, today - 56, today - 1);
    expect(rates[6], 1);
    expect(rates[3], 0);
    expect(weekdayExtremes(rates, 56)!.best, 6);
    expect(weekdayExtremes(rates, 14), isNull);
    final best = records(p, sunday: false)!;
    expect(best.week, (Day.of(2026, 10, 26), 2));
    expect(best.month.$1, Day.of(2026, 11, 1));
    expect(records(progress([]), sunday: false), isNull);
  });

  test('a comeback needs a break of three days', () {
    expect(longestComeback(progress(days(0, 9))), 0);
    expect(longestComeback(progress([...days(0, 7), ...days(10, 20)])), 0);
    expect(longestComeback(progress([...days(0, 7), ...days(11, 20)])), 8);
  });

  test('a challenge is saved and read back', () {
    final c = Challenge(today, 14, Goal.habit, 9, 'h_1/2');
    expect(Challenge.parse(c.text)!.text, c.text);
    for (final bad in [null, '', 'x/7/done/3/', '2026-12-25/8/done/3/']) {
      expect(Challenge.parse(bad), isNull);
    }
  });

  test('the table quotes names, and never holds a formula', () {
    final state = HabitsState(
      habits: [
        Habit(id: 'a', name: 'Read, "a lot"', icon: 'book', created: today - 1),
        Habit(id: 'b', name: '=1+1', icon: 'star', created: today),
      ],
      logs: {
        'a': {today - 1, today},
      },
    );
    final table = habitTable(
      state,
      Progress(
        today: today,
        logs: state.logs,
        created: {for (final h in state.habits) h.id: h.created},
      ),
      {today},
    );
    expect(
      table,
      '\uFEFFDate,Weekday,"Read, ""a lot""",\'=1+1,Habits done,Habits in all,'
      'Perfect day,Meaningful day\r\n'
      '2026-12-24,Thursday,1,,1,1,1,0\r\n'
      '2026-12-25,Friday,1,0,1,2,0,1\r\n',
    );
  });

  testWidgets('statistics for everything, then for one habit', (tester) async {
    await open(tester, did([...days(1, 30), ...days(61, 75)]));
    await tester.tap(label('Heatmap'));
    await tester.pumpAndSettle();
    await tapText(tester, 'Statistics');
    // 45 of the 85 days since 1 October.
    expect(find.text('53%'), findsWidgets);
    expect(find.text('45 of 85 habits done'), findsOne);
    await tester.tap(find.text('30 days'));
    await tester.pumpAndSettle();
    expect(find.text('100%'), findsWidgets);
    expect(find.text('Up from 0% in the 30 days before'), findsOne);
    expect(find.text('Thursday 24 December'), findsOne);
    await tester.tap(label(RegExp('^Wednesday 23 December, 100%, 1 of 1')));
    await tester.pumpAndSettle();
    expect(find.text('Wednesday 23 December'), findsOne);
    await scrollTo(tester, 'Best so far');
    await tester.tap(label(RegExp('^Read, 100%')));
    await tester.pumpAndSettle();
    expect(find.text('Done on 45 of 85 days'), findsOne);
    await scrollTo(tester, 'In total');
    expect(find.text('30 days'), findsWidgets);
  });

  testWidgets('statistics wait for a first whole day', (tester) async {
    await open(
      tester,
      MemoryStore({
        'habit_list': '[{"id":"h","name":"Read","created":"2026-12-25"}]',
      }),
    );
    await tester.tap(label('Heatmap'));
    await tester.pumpAndSettle();
    await tapText(tester, 'Statistics');
    expect(find.textContaining('Come back tomorrow'), findsOne);
  });

  testWidgets('a challenge is set, reached and put away', (tester) async {
    final store = did([], more: {'marks': '{$quiet}'});
    await open(tester, store);
    await tester.tap(find.text('Your week'));
    await tester.pumpAndSettle();
    await tapText(tester, 'Challenge');
    await tester.tap(find.text('One habit'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('7 days'));
    await tester.pumpAndSettle();
    expect(find.text('4'), findsOne); // half of the week
    for (var n = 0; n < 3; n++) {
      await tester.tap(label('Less'));
      await tester.pumpAndSettle();
    }
    expect(find.text('time'), findsOne);
    await tapText(tester, 'Start the challenge');
    await tester.drag(find.byType(ListView).last, const Offset(0, 900));
    await tester.pumpAndSettle();
    await tester.tap(label('Back'));
    await tester.pumpAndSettle();
    await scrollTo(tester, 'Read, 1 time');
    expect(label('Challenge, Read, 1 time. 0 so far, 7 days left'), findsOne);
    await tester.drag(find.byType(ListView).first, const Offset(0, 900));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Read'));
    await tester.pumpAndSettle(const Duration(seconds: 1));
    await tester.tapAt(const Offset(195, 60)); // the perfect day
    await tester.pumpAndSettle();
    await tester.tap(find.text('You reached your goal'));
    await tester.pumpAndSettle();
    expect(find.text('You did it'), findsOne);
    await tapText(tester, 'Not now');
    expect(find.text('You reached your goal'), findsNothing);
    expect(store.read('marks'), contains('won:2026-12-25:0'));
    expect(store.read('marks'), isNot(contains('"challenge"')));
  });

  testWidgets('a challenge that ran out', (tester) async {
    final store = did(
      days(0, 5),
      more: {'marks': '{$quiet,"challenge":"2026-12-10/14/done/12/"}'},
    );
    await open(tester, store);
    await tester.tap(find.text('Your challenge is over'));
    await tester.pumpAndSettle();
    // The 19th to the 23rd.
    expect(find.textContaining('You got 33% of the way'), findsOne);
    await tapText(tester, 'Set a new challenge');
    expect(find.text('New challenge'), findsOne);
    expect(store.read('marks'), isNot(contains('won:')));
  });

  testWidgets('titles are offered once, and one can be worn', (tester) async {
    final store = MemoryStore({
      'habit_list':
          '[{"id":"h","name":"Read","icon":"book","created":"2026-10-01"}]',
      'marks': '{"review":"2026-12-14"}',
      for (final n in days(0, 30)) 'habit_log_h_${(today - n).key}': true,
    });
    await open(tester, store);
    await tester.tap(find.text('You earned 3 titles'));
    await tester.pumpAndSettle();
    expect(find.text('No title picked'), findsOne);
    expect(find.text('Read, 30 times'), findsOne);
    await tester.tap(find.text('Reader'));
    await tester.pumpAndSettle();
    expect(find.text('Reader'), findsNWidgets(2));
    await open(tester, store);
    expect(find.textContaining('You earned'), findsNothing);
    await tester.tap(find.text('Your week'));
    await tester.pumpAndSettle();
    await scrollTo(tester, 'Titles');
    expect(find.text('Reader'), findsOne);
  });

  testWidgets('exporting comes with Pro', (tester) async {
    final shop = FakeShop(), exporter = FakeExporter();
    Future<void> settings() async {
      await tester.pumpWidget(
        ProviderScope(
          key: UniqueKey(),
          overrides: [
            storeProvider.overrideWithValue(did(days(0, 3))),
            accountServiceProvider.overrideWithValue(null),
            reminderServiceProvider.overrideWithValue(null),
            shopProvider.overrideWithValue(shop),
            nowProvider.overrideWithValue(() => app.now),
            exporterProvider.overrideWithValue(exporter),
          ],
          child: const LifestreakApp(),
        ),
      );
      await tester.pumpAndSettle();
      SettingsPage.open(tester.element(find.text('Today').first));
      await tester.pumpAndSettle();
      await tapText(tester, 'Export your habits');
    }

    await settings();
    expect(find.text('Get Pro'), findsOne);
    expect(exporter.text, isNull);
    shop.paid = true;
    await settings();
    expect(exporter.name, 'lifestreak-2026-12-25.csv');
    expect(exporter.text, contains('2026-12-25,Friday,1,1,1,1,0'));
    exporter.fails = true;
    await tapText(tester, 'Export your habits');
    expect(find.textContaining('That didn’t work'), findsOne);
  });

  for (final scale in [1.0, 2.0]) {
    testWidgets('new pages on a small phone, text at ${scale}x', (
      tester,
    ) async {
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      for (final marks in [
        '{$quiet}',
        '{$quiet,"challenge":"2026-12-20/30/habit/12/h"}',
      ]) {
        for (final page in ['Challenge', 'Statistics', 'Titles']) {
          await open(tester, did([...days(0, 40), 60], more: {'marks': marks}));
          tester.view.physicalSize = const Size(320, 568) * 3;
          await tester.pumpAndSettle();
          await tester.ensureVisible(find.text('Your week'));
          await tester.pumpAndSettle();
          await tester.tap(find.text('Your week'));
          await tester.pumpAndSettle();
          await tapText(tester, page);
          if (marks == '{$quiet}' && page == 'Challenge') {
            await tester.tap(label('One habit').hitTestable());
            await tester.pumpAndSettle();
          }
          for (var n = 0; n < 4; n++) {
            await tester.drag(
              find.byType(ListView).hitTestable().first,
              const Offset(0, -450),
            );
            await tester.pumpAndSettle();
          }
        }
      }
    });
  }
}
