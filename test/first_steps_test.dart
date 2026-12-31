import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lifestreak/core/store.dart';
import 'package:lifestreak/core/widgets.dart';
import 'package:lifestreak/features/habits/today_page.dart';
import 'package:material_ui/material_ui.dart';

import 'app_test.dart' show FakeReminders, label, now, open, scrollTo;

Future<void> tap(WidgetTester tester, Finder what) async {
  await tester.ensureVisible(what);
  await tester.pumpAndSettle();
  await tester.tap(what);
  await tester.pumpAndSettle();
}

bool enabled(WidgetTester tester, String button) =>
    tester.widget<BigButton>(find.widgetWithText(BigButton, button)).onTap !=
    null;

void main() {
  setUp(() => now = DateTime(2026, 12, 25, 9));

  testWidgets('picks habits, tries a tap, sets a reminder, opens Today', (
    tester,
  ) async {
    final store = MemoryStore(), reminders = FakeReminders();
    await open(tester, store, reminders: reminders);
    await tap(tester, find.text('Get started'));
    expect(enabled(tester, 'Continue'), false);

    await tap(tester, find.text('Read 10 pages'));
    await tap(tester, find.text('Drink water'));
    await tap(tester, find.text('Write my own'));
    await tester.enterText(find.byType(TextField), 'Stretch');
    await tester.pump();
    await tap(tester, find.text('Add habit'));
    // A fourth isn't taken, but one can make room for it.
    await tap(tester, find.text('Meditate'));
    await tap(tester, find.text('Drink water'));
    await tap(tester, find.text('Meditate'));
    expect(store.keys, isEmpty);
    await tap(tester, find.text('Continue'));

    expect(find.textContaining('A month could'), findsNothing);
    await tap(tester, find.text('Read 10 pages'));
    expect(find.textContaining('A month could'), findsOne);
    await tap(tester, find.text('Continue'));

    await tap(tester, find.text('Morning'));
    await tap(tester, find.text('Remind me at 8:00 AM'));

    // The try didn't count.
    expect(label('0 of 3 habits done today. Tap one to start'), findsOne);
    final rows = tester.widgetList<HabitRow>(find.byType(HabitRow));
    expect(rows.map((r) => r.habit.name), [
      'Read 10 pages',
      'Stretch',
      'Meditate',
    ]);
    expect(rows.map((r) => r.habit.id).toSet(), hasLength(3));
    expect(store.read('reminder_times'), '08:00');
    expect(reminders.times.first, DateTime(2026, 12, 26, 8));

    await open(tester, store, reminders: reminders);
    expect(label('0 of 3 habits done today. Tap one to start'), findsOne);
  });

  testWidgets('goes on without reminders when the phone says no', (
    tester,
  ) async {
    final store = MemoryStore();
    await open(tester, store, reminders: FakeReminders()..allowed = false);
    await tap(tester, find.text('Get started'));
    await tap(tester, find.text('Exercise'));
    await tap(tester, find.text('Continue'));
    await tap(tester, find.text('Continue'));
    await tap(tester, find.text('Remind me at 8:00 PM'));
    expect(find.textContaining('isn’t letting Lifestreak'), findsOne);
    await tap(tester, find.text('Not now'));
    expect(find.text('Exercise'), findsOne);
    expect(store.read('reminder_times'), null);
  });

  testWidgets('back keeps what was picked, and leads to the cover', (
    tester,
  ) async {
    await open(tester, MemoryStore());
    await tap(tester, find.text('Get started'));
    await tap(tester, find.text('Exercise'));
    await tap(tester, find.text('Continue'));
    // Without reminders, the try is the last step.
    expect(find.text('Start today'), findsOne);
    await tester.binding.defaultBinaryMessenger.handlePlatformMessage(
      'flutter/navigation',
      const JSONMethodCodec().encodeMethodCall(const MethodCall('popRoute')),
      (_) {},
    );
    await tester.pumpAndSettle();
    expect(enabled(tester, 'Continue'), true);
    await tap(tester, label('Back'));
    expect(find.text('I have an account'), findsNothing);
    expect(find.text('Get started'), findsOne);
  });

  testWidgets('skipping opens an empty Today, and stays skipped', (
    tester,
  ) async {
    final store = MemoryStore();
    await open(tester, store);
    await tap(tester, find.text('Get started'));
    await tap(tester, find.text('Skip for now'));
    expect(find.text('Pick a first habit'), findsOne);
    await open(tester, store);
    expect(find.text('Pick a first habit'), findsOne);
  });

  testWidgets('fits a small phone with large text', (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 1.6;
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    await open(tester, MemoryStore(), reminders: FakeReminders());
    tester.view.physicalSize = const Size(320, 568) * 3;
    await tester.pumpAndSettle();
    await tap(tester, find.text('Get started'));
    await scrollTo(tester, 'Drink water');
    await tap(tester, find.text('Drink water'));
    await tap(tester, find.text('Continue'));
    await tap(tester, find.text('Continue'));
    await tap(tester, find.text('Not now'));
    expect(label(RegExp('^0 of 1 habits done')), findsOne);
  });
}
