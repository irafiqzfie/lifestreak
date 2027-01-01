import 'package:flutter_test/flutter_test.dart';
import 'package:lifestreak/core/day.dart';
import 'package:lifestreak/core/icons.dart';
import 'package:lifestreak/core/plan.dart';
import 'package:lifestreak/core/progress.dart';
import 'package:lifestreak/core/store.dart';
import 'package:lifestreak/features/challenges/challenge.dart';
import 'package:lifestreak/features/habits/habits_page.dart';
import 'package:lifestreak/features/heatmap/heat_grid.dart';
import 'package:lifestreak/features/moments/daily_message.dart';
import 'package:lifestreak/features/stats/stats.dart';
import 'package:material_ui/material_ui.dart';

import 'app_test.dart' as app show now;
import 'app_test.dart' hide main, now;

final today = Day.of(2026, 12, 25); // a Friday
const mwf = 1 + 4 + 16;
final gym = HabitPlan.of(mwf);

Progress make(Map<String, (List<int>, HabitPlan)> habits, {Day? on}) =>
    Progress(
      today: on ?? today,
      logs: {
        for (final MapEntry(:key, value: (ago, _)) in habits.entries)
          key: {for (final n in ago) today - n},
      },
      created: {for (final id in habits.keys) id: today - 30},
      plans: {
        for (final MapEntry(:key, value: (_, plan)) in habits.entries)
          key: plan,
      },
    );

void main() {
  setUp(() => app.now = DateTime(2026, 12, 25, 9));

  group('a plan', () {
    test('counts on its days', () {
      expect(today.weekday, DateTime.friday);
      expect(
        [for (var i = 0; i < 7; i++) gym.counts(today + i)],
        [true, false, false, true, false, true, false],
      );
      expect(gym.nextAfter(today), today + 3);
      expect(HabitPlan.of(127), HabitPlan.everyDay);
    });

    test('new days leave the past alone', () {
      final plan = gym.withDays(127, today);
      expect(plan.counts(today - 1), isFalse);
      expect(plan.counts(today + 1), isTrue);
      // Changed back the same day, as if nothing had happened.
      expect(plan.withDays(mwf, today), gym);
    });

    test('a pause ends with the days from before it', () {
      final paused = gym.pausedFrom(today);
      expect(paused.isPaused, isTrue);
      expect(paused.pausedSince, today);
      expect(paused.days, mwf);
      expect(paused.counts(today + 3), isFalse);
      expect(paused.counts(today - 2), isTrue);
      expect(paused.nextAfter(today), isNull);
      expect(paused.resumedFrom(today), gym);
      final again = paused.resumedFrom(today + 4);
      expect(again.counts(today + 3), isFalse);
      expect(again.counts(today + 5), isTrue);
      // Days can change during the pause.
      final changed = paused.withDays(127, today + 2);
      expect(changed.isPaused, isTrue);
      expect(changed.counts(today + 3), isFalse);
      expect(changed.resumedFrom(today + 4).counts(today + 4), isTrue);
      final always = HabitPlan.everyDay.pausedFrom(today);
      expect(always.days, 127);
      expect(always.resumedFrom(today), HabitPlan.everyDay);
    });

    test('can be saved, and damaged text is left out', () {
      for (final plan in [
        gym,
        gym.pausedFrom(today),
        gym.pausedFrom(today).withDays(3, today + 1),
        HabitPlan.everyDay,
      ]) {
        expect(HabitPlan.parse(plan.text), plan);
      }
      expect(HabitPlan.parse('x,2026-12-01:900,2026-12-02:3').days, 3);
    });

    test('is put into words', () {
      expect([127, 31, 96, 64, 3, mwf].map(describeDays), [
        'Every day',
        'Weekdays',
        'Weekends',
        'Sundays',
        'Mon and Tue',
        'Mon, Wed and Fri',
      ]);
    });
  });

  group('rest days', () {
    // Friday today, Wednesday and Monday before it, then Friday the 18th.
    final p = make({
      'gym': ([0, 2, 4, 7], gym),
    });

    test('never break a streak', () {
      expect(p.habitStreak('gym'), 4);
      expect(p.bestHabitStreak('gym'), 4);
      expect(p.dayStreak, 4);
      expect(p.bestDayStreak, 4);
      expect(p.perfectRun, 4);
    });

    test('but a missed day that counts does', () {
      final p = make({
        'gym': ([0, 4, 7], gym),
      });
      expect(p.habitStreak('gym'), 1);
      expect(p.bestHabitStreak('gym'), 2);
      final ended = p.endedStreak!;
      expect((ended.from, ended.to, ended.days), (today - 7, today - 4, 2));
      expect(ended.missed, [today - 2]);
    });

    test('a streak waits over a weekend until Monday is over', () {
      final done = {
        'gym': ([0, 2, 4], gym),
      };
      expect(make(done, on: today + 3).dayStreak, 3);
      expect(make(done, on: today + 3).endedStreak, isNull);
      expect(make(done, on: today + 4).dayStreak, 0);
      expect(make(done, on: today + 2).lastKept, today + 2);
      expect(make(done, on: today + 4).lastKept, today + 4);
    });

    test('lower no score, and a tick on one counts', () {
      expect(p.totalOn(today - 1), 0);
      expect(p.isRest(today - 1), isTrue);
      expect(p.isPerfect(today - 1), isFalse);
      expect(p.chances(today - 7, today), 4);
      expect(p.rate(today - 7, today), 1);
      expect(describeDay(p, today - 1), 'Rest day');
      expect(describeDay(p, today - 31), 'Before your first habit');
      final extra = make({
        'gym': ([0, 1, 2], gym),
        'read': ([0, 1, 2], HabitPlan.everyDay),
      });
      expect(extra.totalOn(today - 1), 2);
      expect(extra.isPerfect(today - 1), isTrue);
      expect(extra.totalOn(today - 3), 1);
      expect(extra.habitStreak('gym'), 3);
    });

    test('are left out of weekday figures, messages and challenges', () {
      final rates = weekdayRates(p, today - 30, today);
      expect(rates[2], isNull);
      expect(rates[5], isNotNull);
      expect(weekdayExtremes(rates, 30), isNotNull);
      expect(
        dailyMessage(p),
        dailyMessage(
          make({
            'gym': ([0, 1, 2], HabitPlan.everyDay),
          }),
        ),
      );
      expect(Challenge.most(p, Goal.done, '', 7), 3);
      expect(Challenge.most(p, Goal.perfect, '', 7), 3);
      expect(Challenge.most(p, Goal.habit, 'gym', 14), 6);
    });

    test('a pause keeps the streak', () {
      final p = make({
        'gym': (
          [0, 10, 11, 12],
          HabitPlan.everyDay.pausedFrom(today - 9).resumedFrom(today),
        ),
      });
      expect(p.habitStreak('gym'), 4);
      expect(p.chances(today - 12, today), 4);
    });
  });

  const two = '[{"id":"h_1","name":"Read"},{"id":"h_2","name":"Run"}]';

  testWidgets('choose the days of a new habit, and see it rest', (
    tester,
  ) async {
    final store = MemoryStore({'habit_list': two});
    await open(tester, store);
    await tester.tap(label('New habit'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Gym');
    await tester.pump();
    for (final day in ['Tuesday', 'Thursday', 'Friday', 'Saturday', 'Sunday']) {
      await tester.ensureVisible(label(day));
      await tester.tap(label(day));
      await tester.pumpAndSettle();
    }
    expect(find.textContaining('Mon and Wed'), findsOne);
    await scrollTo(tester, 'Create habit');
    await tester.tap(find.text('Create habit'));
    await tester.pumpAndSettle();
    // Today is a Friday.
    expect(find.text('/2'), findsOne);
    expect(find.text('Gym'), findsNothing);
    await tester.tap(find.text('1 resting today'));
    await tester.pumpAndSettle();
    expect(find.text('Next on Monday'), findsOne);

    // Doing it anyway counts.
    await tester.tap(find.text('Gym'));
    await tester.pumpAndSettle();
    expect(find.text('/3'), findsOne);
    expect(find.textContaining('resting today'), findsNothing);

    app.now = DateTime(2026, 12, 28, 9);
    await open(tester, store);
    expect(find.text('Gym'), findsOne);
    expect(find.text('/3'), findsOne);
    expect(find.textContaining('resting today'), findsNothing);
  });

  testWidgets('pause a habit and start it again', (tester) async {
    final store = MemoryStore({
      'habit_list': '[{"id":"h_1","name":"Read"}]',
      'habit_log_h_1_2026-12-23': true,
      'habit_log_h_1_2026-12-24': true,
    });
    await open(tester, store);
    await tester.longPress(find.text('Read'));
    await tester.pumpAndSettle();
    await scrollTo(tester, 'Pause habit');
    await tester.tap(find.text('Pause habit'));
    await tester.pumpAndSettle();
    expect(find.text('A day off'), findsOne);
    expect(find.text('Rest day'), findsOne);

    app.now = DateTime(2027, 1, 5, 9);
    await open(tester, store);
    expect(find.textContaining('streak ended'), findsNothing);
    await tester.tap(find.text('1 resting today'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Read'));
    await tester.pumpAndSettle();
    expect(find.text('Paused since 25 December'), findsOne);
    await tester.tap(find.text('Start again'));
    await tester.pumpAndSettle();
    expect(find.text('2 days'), findsOne);
    expect(store.keys.where((k) => k.startsWith('habit_log_')), hasLength(2));
  });

  testWidgets('put habits in order', (tester) async {
    final store = MemoryStore({'habit_list': two});
    await open(tester, store);
    await tester.tap(label('Arrange your habits'));
    await tester.pumpAndSettle();
    double top(String name) => tester.getTopLeft(find.text(name).last).dy;
    expect(top('Read'), lessThan(top('Run')));
    final handle = find.descendant(
      of: find.byType(HabitsPage),
      matching: find.byWidgetPredicate(
        (w) => w is LineIcon && w.icon == Ico.drag,
      ),
    );
    final drag = await tester.startGesture(tester.getCenter(handle.first));
    await tester.pump(const Duration(milliseconds: 100));
    for (var i = 0; i < 10; i++) {
      await drag.moveBy(const Offset(0, 9));
      await tester.pump(const Duration(milliseconds: 30));
    }
    await drag.up();
    await tester.pumpAndSettle();
    expect(top('Run'), lessThan(top('Read')));
    await open(tester, store);
    expect(top('Run'), lessThan(top('Read')));
  });

  testWidgets('a habit has a reminder of its own', (tester) async {
    final reminders = FakeReminders();
    final store = MemoryStore({'habit_list': two});
    await open(tester, store, reminders: reminders);
    await tester.longPress(find.text('Read'));
    await tester.pumpAndSettle();
    for (final day in ['Saturday', 'Sunday']) {
      await tester.ensureVisible(label(day));
      await tester.tap(label(day));
      await tester.pumpAndSettle();
    }
    await tester.ensureVisible(find.text('Remind me of this'));
    await tester.tap(find.text('Remind me of this'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    expect(find.text('At 8:00 PM'), findsOne);
    expect(reminders.all, isEmpty); // not before it's saved
    await scrollTo(tester, 'Save');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(reminders.all.first, (
      at: DateTime(2026, 12, 25, 20),
      habit: 'h_1',
      name: 'Read',
    ));
    // Quiet at the weekend, and today once it's done.
    expect(reminders.times[1], DateTime(2026, 12, 28, 20));
    await tester.tap(find.text('Read'));
    await tester.pumpAndSettle();
    expect(reminders.times.first, DateTime(2026, 12, 28, 20));

    await tester.longPress(find.text('Read'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(label('Remove the reminder'));
    await tester.tap(label('Remove the reminder'));
    await tester.pumpAndSettle();
    await scrollTo(tester, 'Save');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(reminders.all, isEmpty);
    expect(store.read('habit_reminders'), isNull);
  });

  testWidgets('many reminders stay under the phone’s limit', (tester) async {
    final reminders = FakeReminders();
    await open(
      tester,
      MemoryStore({
        'habit_list':
            '[${[for (var i = 0; i < 6; i++) '{"id":"h_$i","name":"Habit $i"}'].join(',')}]',
        'reminder_times': '10:00,11:00,12:00,13:00,14:00,15:00',
        'habit_reminders':
            '{${[for (var i = 0; i < 6; i++) '"h_$i":${1000 + i}'].join(',')},"gone":900}',
      }),
      reminders: reminders,
    );
    expect(reminders.all, hasLength(60));
    expect([...reminders.times]..sort(), reminders.times);
    expect(reminders.all.any((r) => r.habit == 'gone'), isFalse);
  });

  for (final scale in [1.0, 2.0]) {
    testWidgets('small phone, text at ${scale}x, no overflow', (tester) async {
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await open(
        tester,
        MemoryStore({
          'habit_list': two,
          'habit_reminders': '{"h_1":1200}',
          'marks': '{"plan:h_2":"2026-12-20:0","plan:h_1":"1970-01-01:21"}',
        }),
        reminders: FakeReminders(),
      );
      tester.view.physicalSize = const Size(320, 568) * 3;
      await tester.pumpAndSettle();
      Future<void> through(Finder list) async {
        for (var i = 0; i < 8; i++) {
          await tester.drag(list, const Offset(0, -300));
          await tester.pumpAndSettle();
        }
      }

      await tester.scrollUntilVisible(
        find.text('1 resting today'),
        200,
        scrollable: find.byType(Scrollable).hitTestable().last,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('1 resting today'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Run'));
      await tester.pumpAndSettle();
      expect(find.text('Paused since 20 December'), findsOne);
      await through(find.byType(ListView).last);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      await tester.ensureVisible(label('Arrange your habits'));
      await tester.pumpAndSettle();
      await tester.tap(label('Arrange your habits'));
      await tester.pumpAndSettle();
      expect(find.byType(HabitsPage), findsOne);
      expect(find.textContaining('reminder at 8:00 PM'), findsOne);
      await through(find.byType(CustomScrollView).last);
    });
  }
}
