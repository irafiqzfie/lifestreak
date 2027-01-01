import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lifestreak/core/clock.dart';
import 'package:lifestreak/core/day.dart';
import 'package:lifestreak/core/icons.dart';
import 'package:lifestreak/core/store.dart';
import 'package:lifestreak/core/theme.dart';
import 'package:lifestreak/features/account/account_service.dart';
import 'package:lifestreak/features/habits/earlier_icons.dart';
import 'package:lifestreak/features/heatmap/heat_grid.dart';
import 'package:lifestreak/features/pro/shop.dart';
import 'package:lifestreak/features/reminders/reminder_service.dart';
import 'package:lifestreak/main.dart';
import 'package:material_ui/material_ui.dart';

final oldList =
    '[{"id":"h_1","name":"Read"},{"id":"h_2","name":"Run","iconCodePoint":${earlierIcons.keys.first}}]';

var now = DateTime(2026, 12, 25, 9);

class FakeAccounts implements AccountService {
  final _changes = StreamController<Account?>.broadcast();
  final sent = <String>[];
  AccountProblem? fails;
  @override
  bool offersApple = false;
  @override
  bool usesApple = false;
  @override
  Account? current;
  @override
  Stream<Account?> get changes => _changes.stream;

  void become(String? email) => _changes.add(
    current = email == null ? null : (id: 'id of $email', email: email),
  );

  @override
  Future<void> signIn(String email, String password) async {
    if (password != 'secret123') throw AccountProblem.wrongDetails;
    become(email);
  }

  @override
  Future<void> create(String email, String password) async {
    if (fails case final problem?) throw problem;
    become(email);
  }

  @override
  Future<void> resetPassword(String email) async => sent.add(email);

  @override
  Future<void> signOut() async => become(null);
  @override
  Future<void> signInWithApple() async {
    if (fails case final problem?) throw problem;
    usesApple = true;
    become('x1y2@privaterelay.appleid.com');
  }

  @override
  Future<void> deleteAccount(String? password) async {
    if (usesApple ? password != null : password != 'secret123') {
      throw AccountProblem.wrongDetails;
    }
    if (fails case final problem?) throw problem;
    become(null);
  }
}

class FakeReminders implements ReminderService {
  bool allowed = true;
  var all = <Reminder>[];
  List<DateTime> get times => [for (final reminder in all) reminder.at];
  @override
  Future<bool> allow() async => allowed;
  @override
  Future<void> schedule(List<Reminder> reminders) async => all = reminders;
}

class FakeShop implements Shop {
  final _changes = StreamController<void>.broadcast();
  String? sells = r'$9.99';
  bool paid = false;
  bool offline = false;
  Future<BuyResult> Function()? onBuy;

  @override
  Stream<void> get changes => _changes.stream;
  @override
  Future<String?> price() async => sells;
  @override
  Future<bool> owned() async => offline ? throw 'offline' : paid;
  @override
  Future<BuyResult> buy() => onBuy!();
  @override
  Future<bool> restore() async => paid;
  @override
  bool get canManage => true;
  @override
  Future<void> manage() async => paid = false;

  void becomePaid() {
    paid = true;
    _changes.add(null);
  }
}

Future<void> open(
  WidgetTester tester,
  Store store, {
  AccountService? accounts,
  ReminderService? reminders,
  Shop? shop,
}) async {
  tester.view.physicalSize = const Size(390, 844) * 3;
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      key: UniqueKey(),
      overrides: [
        storeProvider.overrideWithValue(store),
        accountServiceProvider.overrideWithValue(accounts),
        reminderServiceProvider.overrideWithValue(reminders),
        shopProvider.overrideWithValue(shop),
        nowProvider.overrideWithValue(() => now),
      ],
      child: const LifestreakApp(),
    ),
  );
  await tester.pumpAndSettle();
}

Finder label(Pattern text) => find.bySemanticsLabel(text);

Future<void> scrollTo(WidgetTester tester, String text) async {
  await tester.scrollUntilVisible(
    find.text(text),
    150,
    scrollable: find.byType(Scrollable).hitTestable().first,
  );
  await tester.ensureVisible(find.text(text));
  await tester.pumpAndSettle();
}

void main() {
  setUp(() => now = DateTime(2026, 12, 25, 9));

  testWidgets('first run: welcome, add a habit, one tap, second tap undoes', (
    tester,
  ) async {
    final store = MemoryStore();
    await open(tester, store);
    await tester.tap(find.text('Get started'));
    await tester.pumpAndSettle();
    await scrollTo(tester, 'Write my own');
    await tester.tap(find.text('Write my own'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '  Stretch ');
    await tester.pump();
    await tester.tap(find.text('Add habit'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Start today'));
    await tester.pumpAndSettle();

    expect(label('0 of 1 habits done today. Tap one to start'), findsOne);
    await tester.tap(find.text('Stretch'));
    await tester.pumpAndSettle();
    expect(label('1 of 1 habits done today. Perfect day'), findsOne);
    expect(store.keys.where((k) => k.endsWith('_2026-12-25')), hasLength(1));

    // Everything is still there after closing and reopening.
    await open(tester, store);
    expect(label('1 of 1 habits done today. Perfect day'), findsOne);

    await tester.tap(find.text('Stretch'));
    await tester.pumpAndSettle();
    expect(label('0 of 1 habits done today. Tap one to start'), findsOne);
    expect(store.keys.where((k) => k.endsWith('_2026-12-25')), isEmpty);
  });

  testWidgets('data saved by the earlier app opens with its history', (
    tester,
  ) async {
    await open(
      tester,
      MemoryStore({
        'habit_list': oldList,
        'habit_log_h_1_2026-12-24': true,
        'habit_log_h_1_2026-12-24_synced_at': '2026-12-24T10:00:00Z',
        'habit_log_h_1_2026-12-23': true,
      }),
    );
    expect(find.text('Read'), findsOne);
    expect(find.text('2 days'), findsOne);
    final icons = tester.widgetList<LineIcon>(find.byType(LineIcon));
    expect(icons.map((i) => i.icon), containsAll([Ico.star, Ico.drop]));
  });

  testWidgets('more icons unfold, and a picked one stays in sight', (
    tester,
  ) async {
    final store = MemoryStore({'habit_list': oldList, 'welcomed': true});
    await open(tester, store);
    await tester.longPress(find.text('Read'));
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel('Music icon'), findsNothing);
    await tester.ensureVisible(find.text('More icons'));
    await tester.tap(find.text('More icons'));
    await tester.pumpAndSettle();
    expect(find.text('More icons'), findsNothing);
    await tester.ensureVisible(find.bySemanticsLabel('Music icon'));
    await tester.tap(find.bySemanticsLabel('Music icon'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Save'));
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    final icons = tester.widgetList<LineIcon>(find.byType(LineIcon));
    expect(icons.map((i) => i.icon), contains(Ico.music));

    await tester.longPress(find.text('Read'));
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel('Music icon'), findsOne);
  });

  test('every icon can be drawn and fits its square', () {
    for (final MapEntry(:key, value: (icon, _)) in habitIcons.entries) {
      final box = icon.path.getBounds();
      expect(box.isEmpty, isFalse, reason: key);
      expect(box.left >= 1 && box.top >= 1, isTrue, reason: key);
      expect(box.right <= 23 && box.bottom <= 23, isTrue, reason: key);
    }
    expect(habitIcons.values.map((v) => v.$2).toSet().length, 48);
  });

  testWidgets('a damaged list does not stop the app opening', (tester) async {
    await open(tester, MemoryStore({'habit_list': '{{', 'welcomed': true}));
    expect(find.text('Pick a first habit'), findsOne);
  });

  testWidgets('a new day starts fresh at midnight', (tester) async {
    now = DateTime(2026, 12, 25, 23, 59);
    await open(tester, MemoryStore({'habit_list': oldList}));
    await tester.tap(find.text('Read'));
    await tester.pumpAndSettle();
    expect(label(RegExp('^1 of 2 habits done today')), findsOne);
    now = DateTime(2026, 12, 26, 0, 0, 1);
    await tester.pump(const Duration(seconds: 62));
    await tester.pumpAndSettle();
    expect(find.text('Saturday 26 December'), findsOne);
    expect(label(RegExp('^0 of 2 habits done today')), findsOne);
    expect(find.text('1 day'), findsOne); // the streak carries on
  });

  testWidgets('hold to edit, then delete with its history', (tester) async {
    final store = MemoryStore({
      'habit_list': oldList,
      'habit_log_h_1_2026-12-24': true,
    });
    await open(tester, store);
    await tester.longPress(find.text('Read'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Read more');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    await tester.longPress(find.text('Read more'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete habit'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete for good'));
    await tester.pumpAndSettle();
    expect(find.text('Read more'), findsNothing);
    expect(find.text('Run'), findsOne);
    expect(store.keys.where((k) => k.startsWith('habit_log_')), isEmpty);
  });

  testWidgets('swipe to the heatmap and open every view and look', (
    tester,
  ) async {
    await open(
      tester,
      MemoryStore({
        'habit_list': oldList,
        for (var d = 1; d < 25; d++)
          'habit_log_h_1_2026-12-${'$d'.padLeft(2, '0')}': true,
      }),
    );
    await tester.fling(find.byType(PageView), const Offset(-300, 0), 1000);
    await tester.pumpAndSettle();
    expect(find.text('24 points'), findsOne);
    for (final tab in ['Week', 'Month', 'Quarter', 'Year', '90 days']) {
      await tester.tap(label(tab).hitTestable());
      await tester.pumpAndSettle();
      expect(find.text(tab == 'Week' ? '6 points' : '24 points'), findsOne);
    }
    await tester.tap(label('Settings').hitTestable());
    await tester.pumpAndSettle();
    for (final name in ['Dark', 'Red to green', 'Sunday']) {
      await tester.tap(label(name));
      await tester.pumpAndSettle();
    }
    final app = tester.widget<MaterialApp>(find.byType(MaterialApp));
    expect(app.themeMode, ThemeMode.dark);
  });

  testWidgets('the heatmap follows the look, and a button swaps its colours', (
    tester,
  ) async {
    await open(
      tester,
      MemoryStore({'habit_list': oldList, 'theme_mode': 'Dark'}),
    );
    await tester.tap(label('Heatmap'));
    await tester.pumpAndSettle();
    HeatGrid grid() => tester.widget(find.byType(HeatGrid));
    expect(grid().ramp, Palette.dark.greens);
    final card = tester.widget<Container>(
      find
          .ancestor(
            of: find.byType(HeatBlocks),
            matching: find.byType(Container),
          )
          .first,
    );
    expect((card.decoration! as BoxDecoration).color, Palette.dark.surface);
    await tester.tap(label('Use red to green').hitTestable());
    await tester.pumpAndSettle();
    expect(grid().ramp, Palette.dark.redToGreens);
    await tester.tap(label('Use green').hitTestable());
    await tester.pumpAndSettle();
    expect(grid().ramp, Palette.dark.greens);
  });

  testWidgets('erasing everything returns to the welcome screen', (
    tester,
  ) async {
    final store = MemoryStore({'habit_list': oldList, 'welcomed': true});
    await open(tester, store);
    await tester.tap(label('Settings').hitTestable());
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Erase everything'),
      200,
      scrollable: find.byType(Scrollable).hitTestable().first,
    );
    await tester.tap(find.text('Erase everything'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Erase'),
      200,
      scrollable: find.byType(Scrollable).hitTestable().first,
    );
    await tester.ensureVisible(find.text('Keep my habits'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Erase'));
    await tester.pumpAndSettle();
    expect(find.text('Get started'), findsOne);
    expect(store.keys.where((k) => k.startsWith('habit_')), isEmpty);
  });

  for (final scale in [1.0, 2.0]) {
    testWidgets('small phone, text at ${scale}x, many habits, no overflow', (
      tester,
    ) async {
      final store = MemoryStore({
        'reminder_times': '08:00',
        'habit_list':
            '[${[for (var i = 0; i < 14; i++) '{"id":"h$i","name":"A fairly long habit name number $i"}'].join(',')}]',
      });
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await open(tester, store, reminders: FakeReminders(), shop: FakeShop());
      tester.view.physicalSize = const Size(320, 568) * 3;
      await tester.pumpAndSettle();
      await tester.tap(find.text('Your week').hitTestable());
      await tester.pumpAndSettle();
      await tester.tap(label('Back'));
      await tester.pumpAndSettle();
      await tester.tap(label('Heatmap'));
      await tester.pumpAndSettle();
      await tester.tap(label('Settings').hitTestable());
      await tester.pumpAndSettle();
      await scrollTo(tester, 'Lifestreak Pro');
      await tester.tap(find.text('Lifestreak Pro'));
      await tester.pumpAndSettle();
      await scrollTo(tester, 'Restore an earlier purchase');
      await tester.tap(label('Close'));
      await tester.pumpAndSettle();
    });
  }

  testWidgets('a missed day can be filled in from the heatmap', (tester) async {
    final store = MemoryStore({
      'habit_list': oldList,
      'habit_log_h_1_2026-12-25': true,
      'habit_log_h_1_2026-12-23': true,
    });
    await open(tester, store);
    await tester.tap(label('Heatmap'));
    await tester.pumpAndSettle();
    await tester.tap(label('Week').hitTestable());
    await tester.pumpAndSettle();
    expect(find.text('1-day streak'), findsOne);
    expect(label('Edit this day'), findsNothing); // today is edited on Today
    final grid = tester.getRect(find.byType(HeatGrid));
    // Yesterday is the sixth of seven columns.
    await tester.tapAt(
      Offset(grid.left + grid.width * 5.5 / 7, grid.bottom - 9),
    );
    await tester.pumpAndSettle();
    expect(find.text('Thursday 24 December'), findsOne);
    await tester.tap(label('Edit this day'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Read').hitTestable());
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();
    expect(store.read('habit_log_h_1_2026-12-24'), true);
    expect(find.text('3-day streak'), findsOne);
  });

  testWidgets('sign in from the welcome screen, then sign out', (tester) async {
    final accounts = FakeAccounts();
    await open(tester, MemoryStore(), accounts: accounts);
    await tester.tap(find.text('I have an account'));
    await tester.pumpAndSettle();
    final signIn = find.text('Sign in').last;
    final email = find.byType(TextField).first;
    final password = find.byType(TextField).last;
    await tester.enterText(email, 'nope');
    await tester.tap(signIn);
    await tester.pumpAndSettle();
    expect(find.textContaining('doesn’t look like'), findsOne);
    await tester.enterText(email, ' me@example.com ');
    await tester.tap(find.text('Forgot your password?'));
    await tester.pumpAndSettle();
    expect(accounts.sent, ['me@example.com']);
    expect(find.textContaining('is on its way'), findsOne);
    await tester.enterText(password, 'wrong');
    await tester.tap(signIn);
    await tester.pumpAndSettle();
    expect(find.textContaining('don’t match'), findsOne);
    await tester.enterText(password, 'secret123');
    await tester.tap(signIn);
    await tester.pumpAndSettle();
    expect(find.text('Pick a first habit'), findsOne);
    await tester.tap(label('Settings').hitTestable());
    await tester.pumpAndSettle();
    await scrollTo(tester, 'Sign out');
    expect(find.text('me@example.com'), findsOne);
    await tester.tap(find.text('Sign out'));
    await tester.pumpAndSettle();
    expect(find.text('Sign in'), findsOne);
  });

  testWidgets('create an account', (tester) async {
    final accounts = FakeAccounts()..fails = AccountProblem.emailTaken;
    await open(tester, MemoryStore(), accounts: accounts);
    await tester.tap(find.text('I have an account'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('I’m new here'));
    await tester.pumpAndSettle();
    final create = find.text('Create account').last;
    await tester.enterText(find.byType(TextField).first, 'me@example.com');
    await tester.enterText(find.byType(TextField).last, 'short');
    await tester.tap(create);
    await tester.pumpAndSettle();
    expect(find.textContaining('at least 8'), findsOne);
    await tester.enterText(find.byType(TextField).last, 'secret123');
    await tester.tap(create);
    await tester.pumpAndSettle();
    expect(find.textContaining('already has an account'), findsOne);
    accounts.fails = null;
    await tester.tap(create);
    await tester.pumpAndSettle();
    expect(accounts.current?.email, 'me@example.com');
    expect(find.text('Pick a first habit'), findsOne);
  });

  testWidgets('deleting the account removes habits only if it worked', (
    tester,
  ) async {
    final accounts = FakeAccounts()
      ..become('me@example.com')
      ..fails = AccountProblem.other;
    final store = MemoryStore({'habit_list': oldList});
    await open(tester, store, accounts: accounts);
    await tester.tap(label('Settings').hitTestable());
    await tester.pumpAndSettle();
    await scrollTo(tester, 'Delete account');
    await tester.tap(find.text('Delete account'));
    await tester.pumpAndSettle();
    await scrollTo(tester, 'Delete account for good');
    await tester.tap(find.text('Delete account for good'));
    await tester.pumpAndSettle();
    expect(find.textContaining('isn’t right'), findsOne);
    expect(store.read('habit_list'), oldList);
    await tester.enterText(find.byType(TextField), 'secret123');
    await scrollTo(tester, 'Delete account for good');
    await tester.tap(find.text('Delete account for good'));
    await tester.pumpAndSettle();
    expect(find.textContaining('are still here'), findsOne);
    expect(store.read('habit_list'), oldList);
    accounts.fails = null;
    await scrollTo(tester, 'Delete account for good');
    await tester.tap(find.text('Delete account for good'));
    await tester.pumpAndSettle();
    expect(find.text('Get started'), findsOne);
    expect(store.read('habit_list'), isNull);
  });

  testWidgets('without the Apple setup there is no Apple button', (
    tester,
  ) async {
    await open(tester, MemoryStore(), accounts: FakeAccounts());
    await tester.tap(find.text('I have an account'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Apple'), findsNothing);
  });

  testWidgets('sign in with Apple, then delete that account', (tester) async {
    final accounts = FakeAccounts()
      ..offersApple = true
      ..fails = AccountProblem.cancelled;
    final store = MemoryStore({'habit_list': oldList});
    await open(tester, store, accounts: accounts);
    await tester.tap(label('Settings').hitTestable());
    await tester.pumpAndSettle();
    await scrollTo(tester, 'Sign in');
    await tester.tap(find.text('Sign in'));
    await tester.pumpAndSettle();

    // Closing Apple's window changes nothing and isn't called a mistake.
    await tester.tap(find.text('Continue with Apple'));
    await tester.pumpAndSettle();
    expect(find.textContaining('didn’t work'), findsNothing);
    expect(find.text('Continue with Apple'), findsOne);
    accounts.fails = AccountProblem.offline;
    await tester.tap(find.text('Continue with Apple'));
    await tester.pumpAndSettle();
    expect(find.textContaining('offline'), findsOne);

    accounts.fails = null;
    await tester.tap(find.text('Continue with Apple'));
    await tester.pumpAndSettle();
    await tester.tap(label('Settings').hitTestable());
    await tester.pumpAndSettle();
    await scrollTo(tester, 'Delete account');
    expect(find.text('Using Sign in with Apple'), findsOne);
    await tester.tap(find.text('Delete account'));
    await tester.pumpAndSettle();
    expect(find.byType(TextField), findsNothing);
    accounts.fails = AccountProblem.cancelled;
    await scrollTo(tester, 'Delete account for good');
    await tester.tap(find.text('Delete account for good'));
    await tester.pumpAndSettle();
    expect(find.textContaining('couldn’t be deleted'), findsNothing);
    expect(store.read('habit_list'), oldList);
    accounts.fails = null;
    await tester.tap(find.text('Delete account for good'));
    await tester.pumpAndSettle();
    expect(find.text('Get started'), findsOne);
    expect(store.read('habit_list'), isNull);
  });

  /// Every day before today done, for both habits.
  Map<String, Object> perfectDays(int days) => {
    'habit_list':
        '[{"id":"h_1","name":"Read","created":"2026-08-01"},'
        '{"id":"h_2","name":"Run","created":"2026-08-01"}]',
    for (var d = 1; d <= days; d++)
      for (final id in ['h_1', 'h_2'])
        'habit_log_${id}_${(Day.from(now) - d).key}': true,
  };

  testWidgets('finishing the last habit celebrates once a day', (tester) async {
    final store = MemoryStore(perfectDays(5));
    await open(tester, store);
    const settle = Duration(seconds: 1);
    await tester.tap(find.text('Read'));
    await tester.pump(settle);
    await tester.pumpAndSettle();
    expect(find.text('Done'), findsNothing);

    // A tap undone straight away isn't celebrated.
    await tester.tap(find.text('Run'));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.tap(find.text('Run'));
    await tester.pump(settle);
    await tester.pumpAndSettle();
    expect(find.text('Done'), findsNothing);

    await tester.tap(find.text('Run'));
    await tester.pump(settle);
    await tester.pumpAndSettle();
    expect(find.text('One more for a perfect week.'), findsOne);
    expect(label('6 of 7 perfect days in a row'), findsOne);
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();

    for (var i = 0; i < 2; i++) {
      await tester.tap(find.text('Run'));
      await tester.pump(settle);
      await tester.pumpAndSettle();
    }
    expect(find.text('Done'), findsNothing);
    expect(label(RegExp('Perfect day')), findsOne);
  });

  testWidgets('a perfect week and a new badge', (tester) async {
    await open(tester, MemoryStore(perfectDays(6)));
    expect(find.text('Bronze badge earned'), findsNothing);
    await tester.tap(find.text('Read'));
    await tester.pumpAndSettle();
    await scrollTo(tester, 'Bronze badge earned');
    await tester.tap(find.text('Run'));
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    expect(find.text('Perfect week'), findsOne);
    expect(find.text('7 perfect days in a row.'), findsOne);
  });

  testWidgets('a reminder can be added, moved and removed', (tester) async {
    final reminders = FakeReminders()..allowed = false;
    final store = MemoryStore({'habit_list': oldList, 'welcomed': true});
    await open(tester, store, reminders: reminders);
    await tester.tap(label('Settings').hitTestable());
    await tester.pumpAndSettle();
    Future<void> add() async {
      await tester.tap(label('Add a reminder'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();
    }

    await add();
    expect(find.textContaining('isn’t letting'), findsOne);
    expect(reminders.times, isEmpty);

    reminders.allowed = true;
    await add();
    expect(find.textContaining('isn’t letting'), findsNothing);
    expect(store.read('reminder_times'), '20:00');
    expect(reminders.times, hasLength(30));
    expect(reminders.times.first, DateTime(2026, 12, 25, 20));
    expect(reminders.times.last, DateTime(2027, 1, 23, 20));

    await tester.tap(find.text('Every day at 8:00 PM'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('AM'));
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    // 8 in the morning has passed, so the first one is tomorrow.
    expect(store.read('reminder_times'), '08:00');
    expect(reminders.times.first, DateTime(2026, 12, 26, 8));

    await tester.tap(label('Remove the 8:00 AM reminder'));
    await tester.pumpAndSettle();
    expect(store.read('reminder_times'), isNull);
    expect(reminders.times, isEmpty);
  });

  testWidgets('several reminders stay under the phone’s limit', (tester) async {
    final reminders = FakeReminders();
    await open(
      tester,
      MemoryStore({
        'habit_list': oldList,
        'reminder_times': '06:00,08:00,12:00,15:00,18:00,21:30',
      }),
      reminders: reminders,
    );
    expect(reminders.times.length, 58); // two of today's have passed
    expect(reminders.times.first, DateTime(2026, 12, 25, 12));
    expect([...reminders.times]..sort(), reminders.times);
  });

  testWidgets('the reminder skips a day once every habit is done', (
    tester,
  ) async {
    final reminders = FakeReminders();
    await open(
      tester,
      MemoryStore({'habit_list': oldList, 'reminder_times': '21:30'}),
      reminders: reminders,
    );
    expect(reminders.times.first, DateTime(2026, 12, 25, 21, 30));
    await tester.tap(find.text('Read'));
    await tester.pumpAndSettle();
    expect(reminders.times.first, DateTime(2026, 12, 25, 21, 30));
    await tester.tap(find.text('Run'));
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    expect(reminders.times.first, DateTime(2026, 12, 26, 21, 30));
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Run'));
    await tester.pumpAndSettle();
    expect(reminders.times.first, DateTime(2026, 12, 25, 21, 30));
  });

  const threeHabits =
      '[{"id":"h_1","name":"Read"},{"id":"h_2","name":"Run"},{"id":"h_3","name":"Rest"}]';

  testWidgets('a fourth habit needs Pro, and buying it lifts the limit', (
    tester,
  ) async {
    final shop = FakeShop();
    final store = MemoryStore({'habit_list': oldList});
    await open(tester, store, shop: shop);
    Future<void> tapNew() async {
      await tester.tap(label('New habit'));
      await tester.pumpAndSettle();
    }

    await tapNew();
    await tester.enterText(find.byType(TextField), 'Rest');
    await tester.pump();
    await tester.tap(find.text('Create habit'));
    await tester.pumpAndSettle();
    await tapNew();
    expect(find.text('Three is a start.\nGo unlimited.'), findsOne);
    expect(find.text(r'$9.99'), findsOne);

    shop.onBuy = () async => BuyResult.cancelled;
    await scrollTo(tester, 'Get Pro');
    await tester.tap(find.text('Get Pro'));
    await tester.pumpAndSettle();
    expect(find.text('Get Pro'), findsOne);

    shop.onBuy = () async => throw 'declined';
    await tester.tap(find.text('Get Pro'));
    await tester.pumpAndSettle();
    expect(find.textContaining('didn’t go through'), findsOne);

    shop.onBuy = () async {
      shop.paid = true;
      return BuyResult.bought;
    };
    await tester.tap(find.text('Get Pro'));
    await tester.pumpAndSettle();
    expect(find.textContaining('You have Pro'), findsOne);
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();
    await tapNew();
    expect(find.text('Create habit'), findsOne);
    expect(store.read('pro'), true);
  });

  testWidgets('a purchase approved later still arrives', (tester) async {
    final shop = FakeShop()..onBuy = () async => BuyResult.waiting;
    await open(tester, MemoryStore({'habit_list': threeHabits}), shop: shop);
    await tester.tap(label('New habit'));
    await tester.pumpAndSettle();
    await scrollTo(tester, 'Get Pro');
    await tester.tap(find.text('Get Pro'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Waiting for approval'), findsOne);
    shop.becomePaid();
    await tester.pumpAndSettle();
    expect(find.textContaining('You have Pro'), findsOne);
  });

  testWidgets('Pro works offline, and its end keeps every habit', (
    tester,
  ) async {
    final shop = FakeShop()..offline = true;
    final store = MemoryStore({'habit_list': threeHabits, 'pro': true});
    await open(tester, store, shop: shop);
    await tester.tap(label('New habit'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Fourth');
    await tester.pump();
    await tester.tap(find.text('Create habit'));
    await tester.pumpAndSettle();
    expect(find.text('Fourth'), findsOne);

    shop.offline = false;
    await open(tester, store, shop: shop);
    expect(store.read('pro'), isNull);
    expect(find.text('Fourth'), findsOne);
    await tester.tap(label('New habit'));
    await tester.pumpAndSettle();
    expect(find.text('Create habit'), findsNothing);
    expect(find.textContaining('Three is a start'), findsOne);
  });

  testWidgets('no price: try again, or restore an earlier purchase', (
    tester,
  ) async {
    final shop = FakeShop()..sells = null;
    await open(
      tester,
      MemoryStore({'habit_list': threeHabits, 'reminder_times': '20:00'}),
      reminders: FakeReminders(),
      shop: shop,
    );
    await tester.tap(label('Settings').hitTestable());
    await tester.pumpAndSettle();
    // The second reminder is part of Pro.
    await tester.tap(label('Add a reminder'));
    await tester.pumpAndSettle();
    expect(find.textContaining('can’t reach'), findsOne);
    shop.sells = r'$9.99';
    await scrollTo(tester, 'Try again');
    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();
    expect(find.text(r'$9.99'), findsOne);
    await scrollTo(tester, 'Restore an earlier purchase');
    await tester.tap(find.text('Restore an earlier purchase'));
    await tester.pumpAndSettle();
    expect(find.text('No earlier purchase was found.'), findsOne);
    shop.paid = true;
    await tester.tap(find.text('Restore an earlier purchase'));
    await tester.pumpAndSettle();
    await scrollTo(tester, 'Manage or cancel');
    await tester.tap(find.text('Manage or cancel'));
    await tester.pumpAndSettle();
    expect(find.text('Get Pro'), findsOne);
  });
}
