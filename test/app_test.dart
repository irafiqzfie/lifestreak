import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lifestreak/core/clock.dart';
import 'package:lifestreak/core/icons.dart';
import 'package:lifestreak/core/store.dart';
import 'package:lifestreak/features/account/account_service.dart';
import 'package:lifestreak/features/habits/earlier_icons.dart';
import 'package:lifestreak/features/heatmap/heat_grid.dart';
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
  Future<void> deleteAccount(String password) async {
    if (password != 'secret123') throw AccountProblem.wrongDetails;
    if (fails case final problem?) throw problem;
    become(null);
  }
}

Future<void> open(
  WidgetTester tester,
  Store store, {
  AccountService? accounts,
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
    await tester.tap(find.text('Write my own'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '  Stretch ');
    await tester.pump();
    await tester.tap(find.text('Create habit'));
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
        'habit_list':
            '[${[for (var i = 0; i < 14; i++) '{"id":"h$i","name":"A fairly long habit name number $i"}'].join(',')}]',
      });
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await open(tester, store);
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
}
