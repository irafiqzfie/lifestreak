import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lifestreak/core/clock.dart';
import 'package:lifestreak/core/day.dart';
import 'package:lifestreak/core/plan.dart';
import 'package:lifestreak/core/store.dart';
import 'package:lifestreak/features/account/account_service.dart';
import 'package:lifestreak/features/habits/habit.dart';
import 'package:lifestreak/features/habits/habits_controller.dart';
import 'package:lifestreak/features/moments/marks.dart';
import 'package:lifestreak/features/sync/journal.dart';
import 'package:lifestreak/features/sync/sync_controller.dart';
import 'package:lifestreak/features/sync/sync_remote.dart';

final today = Day.of(2026, 12, 25);
var now = DateTime.utc(2026, 12, 25, 9);

/// Follows the same rules as FirebaseSyncRemote.
class FakeCloud implements SyncRemote {
  final _tables = {for (final t in SyncTable.values) t: <String, Row>{}};
  var _clock = DateTime.utc(2026, 12, 25, 9);
  bool offline = false;

  /// Runs once, in the middle of the next push.
  Future<void> Function()? during;

  final marks = <String, Map<String, Mark>>{};

  List<Row> rows(SyncTable table) => _tables[table]!.values.toList();

  @override
  Future<void> push(SyncTable table, String account, List<Row> rows) async {
    if (offline) throw StateError('offline');
    final hook = during;
    during = null;
    await hook?.call();
    for (final row in rows) {
      final key = [
        account,
        row['id'] ?? '${row['habit_id']} ${row['date']}',
      ].join(' ');
      final old = _tables[table]![key];
      if (old != null &&
          (old['deleted'] == true ||
              (row['changed_at'] as String).compareTo(old['changed_at']) < 0)) {
        continue;
      }
      _clock = _clock.add(const Duration(minutes: 10));
      _tables[table]![key] = {
        ...row,
        'user_id': account,
        'synced_at': _clock.toIso8601String(),
      };
      if (row['deleted'] == true) {
        _tables[SyncTable.logs]!.removeWhere(
          (key, _) => key.startsWith('$account ${row['id']} '),
        );
      }
    }
  }

  @override
  Future<List<Row>> pull(
    SyncTable table,
    String account,
    String? cursor,
  ) async {
    if (offline) throw StateError('offline');
    return [
      for (final row in rows(table))
        if (row['user_id'] == account &&
            (cursor == null ||
                (row['synced_at'] as String).compareTo(cursor) >= 0))
          row,
    ];
  }

  @override
  Future<void> pushMarks(String account, Map<String, Mark> marks) async {
    if (offline) throw StateError('offline');
    final saved = this.marks[account] ??= {};
    marks.forEach((key, mark) {
      if (mark.at.compareTo(saved[key]?.at ?? '') >= 0) saved[key] = mark;
    });
  }

  @override
  Future<Map<String, Mark>> pullMarks(String account) async =>
      offline ? throw StateError('offline') : {...?marks[account]};
}

class Accounts implements AccountService {
  final _changes = StreamController<Account?>.broadcast(sync: true);
  @override
  Account? current;
  @override
  Stream<Account?> get changes => _changes.stream;
  void become(String? id) =>
      _changes.add(current = id == null ? null : (id: id, email: '$id@x.com'));
  @override
  Future<void> signIn(String email, String password) async {}
  @override
  Future<void> create(String email, String password) async {}
  @override
  Future<void> resetPassword(String email) async {}
  @override
  Future<void> signOut() async => become(null);
  @override
  bool get offersApple => false;
  @override
  bool get usesApple => false;
  @override
  Future<void> signInWithApple() async {}
  @override
  Future<void> deleteAccount(String? password) async => become(null);
}

class Device {
  Device(FakeCloud cloud, {Store? store}) : store = store ?? MemoryStore() {
    box = ProviderContainer(
      overrides: [
        storeProvider.overrideWithValue(this.store),
        nowProvider.overrideWithValue(() => now),
        accountServiceProvider.overrideWithValue(accounts),
        syncRemoteProvider.overrideWithValue(cloud),
      ],
    );
    addTearDown(box.dispose);
    box.listen(syncProvider, (_, _) {});
  }
  final Store store;
  final accounts = Accounts();
  late final ProviderContainer box;

  HabitsController get habits => box.read(habitsProvider.notifier);
  HabitsState get state => box.read(habitsProvider);
  SyncStatus get status => box.read(syncProvider);
  MarksController get moments => box.read(marksProvider.notifier);
  Marks get marks => box.read(marksProvider);
  List<String> get names => [for (final habit in state.habits) habit.name];
  bool done(String name, [Day? day]) => state.isDone(id(name), day ?? today);
  String id(String name) =>
      state.habits.firstWhere((habit) => habit.name == name).id;

  Future<void> signIn(String who) {
    accounts.become(who);
    return sync();
  }

  Future<void> sync() async {
    box.read(syncProvider);
    await box.read(syncProvider.notifier).sync();
    await pumpEventQueue();
  }

  Future<void> add(String name) {
    now = now.add(const Duration(seconds: 1));
    return habits.add(name: name, icon: 'book');
  }

  Future<void> tap(String name) {
    now = now.add(const Duration(seconds: 1));
    return habits.toggle(id(name), today);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late FakeCloud cloud;
  setUp(() {
    now = DateTime.utc(2026, 12, 25, 9);
    cloud = FakeCloud();
  });

  Future<(Device, Device)> pair() async {
    final phone = Device(cloud), tablet = Device(cloud);
    await phone.add('Read');
    await phone.signIn('ana');
    await tablet.signIn('ana');
    return (phone, tablet);
  }

  test('habits made before signing in reach the other device', () async {
    final phone = Device(cloud), tablet = Device(cloud);
    await phone.add('Read');
    await phone.tap('Read');
    await tablet.add('Run');
    await phone.signIn('ana');
    await tablet.signIn('ana');
    await phone.sync();
    expect(phone.names, ['Read', 'Run']);
    expect(tablet.names, unorderedEquals(['Read', 'Run']));
    expect(tablet.done('Read'), isTrue);
    expect([phone.status, tablet.status], everyElement(SyncStatus.synced));
  });

  test('days, pauses and the order reach the other device', () async {
    final (phone, tablet) = await pair();
    now = now.add(const Duration(seconds: 1));
    final run = await phone.habits.add(name: 'Run', icon: 'run', days: 21);
    final read = phone.id('Read');
    await phone.moments.setPlan(read, HabitPlan.everyDay.pausedFrom(today));
    await phone.moments.setOrder([run, read]);
    await phone.sync();
    await tablet.sync();
    List<Habit> all() => tablet.box.read(allHabitsProvider).habits;
    expect([for (final habit in all()) habit.name], ['Run', 'Read']);
    expect(all().first.plan.days, 21);
    expect(all().last.plan.isPaused, isTrue);

    now = now.add(const Duration(minutes: 1));
    await tablet.moments.setPlan(read, HabitPlan.everyDay);
    await tablet.habits.delete(run);
    await tablet.sync();
    await phone.sync();
    expect(phone.names, ['Read']);
    expect(phone.marks.plans, isEmpty);
  });

  test('ticks, undos and edits travel both ways and survive closing', () async {
    final (phone, tablet) = await pair();
    await phone.tap('Read');
    await phone.sync();
    await tablet.sync();
    expect(tablet.done('Read'), isTrue);
    await tablet.tap('Read');
    await tablet.habits.edit(tablet.id('Read'), name: 'Read more', icon: 'pen');
    await tablet.sync();
    await phone.sync();
    expect(phone.names, ['Read more']);
    expect(phone.done('Read more'), isFalse);
    final reopened = Device(cloud, store: phone.store);
    expect(reopened.names, ['Read more']);
    expect(reopened.done('Read more'), isFalse);
  });

  test('changes made offline are sent later, even after closing', () async {
    final (phone, tablet) = await pair();
    cloud.offline = true;
    await phone.tap('Read');
    await phone.sync();
    expect(phone.status, SyncStatus.waiting);
    expect(phone.done('Read'), isTrue);
    cloud.offline = false;
    final reopened = Device(cloud, store: phone.store);
    await reopened.signIn('ana');
    await tablet.sync();
    expect(tablet.done('Read'), isTrue);
  });

  test('the later of two offline changes wins on both devices', () async {
    final (phone, tablet) = await pair();
    await phone.habits.edit(phone.id('Read'), name: 'First', icon: 'book');
    now = now.add(const Duration(minutes: 1));
    await tablet.habits.edit(tablet.id('Read'), name: 'Second', icon: 'book');
    await tablet.sync();
    await phone.sync();
    await tablet.sync();
    expect([phone.names, tablet.names], everyElement(['Second']));
  });

  test('a tap during a sync is neither lost nor undone', () async {
    final (phone, tablet) = await pair();
    await phone.tap('Read');
    cloud.during = () => phone.tap('Read');
    await phone.sync();
    expect(phone.done('Read'), isFalse);
    await phone.sync();
    await tablet.sync();
    expect(tablet.done('Read'), isFalse);
  });

  test('deleting removes a habit everywhere for good', () async {
    final (phone, tablet) = await pair();
    await tablet.tap('Read'); // not sent yet
    await phone.habits.delete(phone.id('Read'));
    await phone.sync();
    await tablet.sync();
    await phone.sync();
    expect([phone.names, tablet.names], everyElement(isEmpty));
    expect(tablet.store.keys.where((k) => k.startsWith('habit_log')), isEmpty);
  });

  test('erasing everything also empties the account', () async {
    final (phone, tablet) = await pair();
    await phone.habits.deleteAll();
    await phone.sync();
    await tablet.sync();
    expect(tablet.names, isEmpty);
  });

  test('meaningful days, rounds and closed moments reach every device, and the '
      'later change wins', () async {
    final (phone, tablet) = await pair();
    await phone.moments.toggleMeaningful(today);
    await phone.moments.toggleMeaningful(today - 3);
    await phone.moments.startRound(today - 1, 14);
    await phone.moments.setReviewed(today - 11);
    await phone.moments.closeStreak(today - 5);
    await phone.sync();
    await tablet.sync();
    expect(tablet.marks.meaningful, {today, today - 3});
    expect(tablet.marks.round!.last, today + 12);
    expect(tablet.marks.reviewed, today - 11);
    expect(tablet.marks.closedStreak, today - 5);

    cloud.offline = true;
    now = now.add(const Duration(seconds: 1));
    await tablet.moments.toggleMeaningful(today);
    now = now.add(const Duration(seconds: 1));
    await phone.moments.toggleMeaningful(today);
    await phone.moments.toggleMeaningful(today);
    await phone.moments.endRound();
    cloud.offline = false;
    await phone.sync();
    await tablet.sync();
    await phone.sync();
    for (final device in [phone, tablet]) {
      expect(device.marks.meaningful, {today, today - 3});
      expect(device.marks.round, isNull);
      expect(Device(cloud, store: device.store).marks.meaningful, {
        today,
        today - 3,
      });
    }

    await phone.habits.deleteAll();
    await phone.sync();
    await tablet.sync();
    expect(tablet.marks.meaningful, isEmpty);
    expect(tablet.marks.closedStreak, isNull);
  });

  test('two people sharing a phone are never mixed', () async {
    final phone = Device(cloud);
    await phone.add('Ana secret');
    await phone.signIn('ana');
    await phone.accounts.signOut();
    expect(phone.names, ['Ana secret']);
    await phone.signIn('ben');
    expect(phone.status, SyncStatus.otherAccount);
    expect(cloud.rows(SyncTable.habits).map((r) => r['user_id']), ['ana']);
    await phone.box.read(syncProvider.notifier).useThisAccount();
    await phone.sync();
    expect(phone.names, isEmpty);
    expect(phone.status, SyncStatus.synced);
    await phone.add('Ben');
    await phone.sync();
    expect(cloud.rows(SyncTable.habits).map((r) => r['user_id']), [
      'ana',
      'ben',
    ]);
  });

  test('without an account nothing is noted or sent', () async {
    final phone = Device(cloud);
    await phone.add('Read');
    await phone.sync();
    expect(phone.status, SyncStatus.off);
    expect(phone.box.read(journalProvider).waiting, isEmpty);
    expect(cloud.rows(SyncTable.habits), isEmpty);
  });
}
