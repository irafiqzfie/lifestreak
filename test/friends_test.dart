import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lifestreak/core/clock.dart';
import 'package:lifestreak/core/day.dart';
import 'package:lifestreak/core/store.dart';
import 'package:lifestreak/features/account/account_service.dart';
import 'package:lifestreak/features/friends/friend.dart';
import 'package:lifestreak/features/friends/friend_challenge.dart';
import 'package:lifestreak/features/friends/friends_controller.dart';
import 'package:lifestreak/features/friends/friends_remote.dart';
import 'package:lifestreak/features/habits/habits_controller.dart';
import 'package:lifestreak/features/home_widget/widget_controller.dart';
import 'package:lifestreak/features/home_widget/widget_service.dart';
import 'package:lifestreak/features/pro/shop.dart';
import 'package:lifestreak/features/moments/marks.dart';
import 'package:lifestreak/features/sync/sync_controller.dart';
import 'package:lifestreak/features/sync/sync_remote.dart';
import 'package:lifestreak/main.dart';
import 'package:material_ui/material_ui.dart';

import 'home_widget_test.dart' show FakeWidget;
import 'sync_test.dart' show Accounts, FakeCloud;

final today = Day.of(2026, 12, 25);
var now = DateTime.utc(2026, 12, 25, 9);

/// Follows the same rules as FirebaseFriendsRemote and firestore.rules.
class FakeFriends implements FriendsRemote {
  final profiles = <String, Profile>{};
  final people = <String, Totals>{};
  final pairs = <String, Friend Function(String me)>{};
  final habits = <String, SharedHabit>{};
  final _changes = StreamController<void>.broadcast(sync: true);
  bool offline = false;
  int _touched = 0;

  void _check() => offline ? throw StateError('offline') : null;

  void _set(
    String pair, {
    required Map<String, String> names,
    required String askedBy,
    bool accepted = false,
    Map<String, Snooze> snoozes = const {},
    FriendChallenge? challenge,
  }) {
    final touched = '${++_touched}';
    pairs[pair] = (me) {
      final other = names.keys.firstWhere((id) => id != me);
      return Friend(
        id: other,
        pair: pair,
        name: names[other]!,
        accepted: accepted,
        askedByMe: askedBy == me,
        touched: touched,
        snoozeFrom: snoozes[other],
        snoozeTo: snoozes[me],
        challenge: challenge,
      );
    };
    _changes.add(null);
  }

  void _again(
    String pair, {
    bool? accepted,
    Map<String, Snooze>? snoozes,
    (FriendChallenge?,)? challenge,
  }) {
    final [a, b] = pair.split('_');
    final forA = pairs[pair]!(a), forB = pairs[pair]!(b);
    _set(
      pair,
      names: {a: forB.name, b: forA.name},
      askedBy: forA.askedByMe ? a : b,
      accepted: accepted ?? forA.accepted,
      snoozes: snoozes ?? {a: ?forA.snoozeTo, b: ?forB.snoozeTo},
      challenge: challenge == null ? forA.challenge : challenge.$1,
    );
  }

  List<Friend> _of(String me) => [
    for (final MapEntry(:key, :value) in pairs.entries)
      if (key.split('_').contains(me)) value(me),
  ];

  @override
  Stream<List<Friend>> friends(String me) => Stream.multi((out) {
    if (!offline) out.add(_of(me));
    final changes = _changes.stream.listen((_) {
      if (!offline) out.add(_of(me));
    });
    out.onCancel = changes.cancel;
  });

  @override
  Future<Profile?> profile(String me) async {
    _check();
    return profiles[me];
  }

  @override
  Future<void> saveProfile(
    String me,
    Profile profile, {
    String? oldCode,
  }) async {
    _check();
    profiles[me] = profile;
  }

  @override
  Future<Asked> ask(String me, Profile profile, String code) async {
    _check();
    final other = profiles.entries
        .where((entry) => entry.value.code == code)
        .firstOrNull;
    if (other == null) return Asked.unknownCode;
    if (other.key == me) return Asked.yourself;
    final pair = Friend.pairOf(me, other.key);
    if (pairs[pair]?.call(me) case final friend?) {
      if (friend.accepted) return Asked.friendsAlready;
      if (friend.askedByMe) return Asked.waiting;
      await accept(pair);
      return Asked.nowFriends;
    }
    _set(
      pair,
      names: {me: profile.name, other.key: other.value.name},
      askedBy: me,
    );
    return Asked.sent;
  }

  @override
  Future<void> accept(String pair) async {
    _check();
    _again(pair, accepted: true);
  }

  @override
  Future<void> remove(String pair) async {
    _check();
    habits.removeWhere((_, habit) => habit.pair == pair);
    pairs.remove(pair);
    _changes.add(null);
  }

  @override
  Future<List<SharedHabit>> shared(String pair) async {
    _check();
    return [
      for (final habit in habits.values)
        if (habit.pair == pair) habit,
    ];
  }

  @override
  Future<void> share(String pair, List<(SharedHabit, Set<Day>)> changes) async {
    _check();
    for (final (habit, days) in changes) {
      final old = habits[habit.id];
      if (old != null && old.leftBy.isNotEmpty && old.leftBy != habit.leftBy) {
        throw StateError('permission-denied');
      }
      habits[habit.id] = habit.copyWith(
        ticks: {...?old?.ticks, for (final day in days) day: habit.ticks[day]!},
      );
    }
    _again(pair);
  }

  @override
  Future<void> snooze(String me, String pair, Snooze snooze) async {
    _check();
    _again(pair, snoozes: {me: snooze});
  }

  @override
  Future<void> setChallenge(String pair, FriendChallenge? challenge) async {
    _check();
    // Travels as it would for real.
    _again(pair, challenge: (FriendChallenge.fromJson(challenge?.toJson()),));
  }

  @override
  Future<Totals?> totals(String person) async {
    _check();
    return people[person];
  }

  @override
  Future<void> publish(String me, Totals totals) async {
    _check();
    // Travels as it would for real.
    people[me] = Totals.fromJson(totals.toJson())!;
  }
}

class Phone {
  Phone(this.cloud, {Store? store, FakeCloud? own})
    : store = store ?? MemoryStore() {
    box = ProviderContainer(
      overrides: [
        storeProvider.overrideWithValue(this.store),
        nowProvider.overrideWithValue(() => now),
        accountServiceProvider.overrideWithValue(accounts),
        syncRemoteProvider.overrideWithValue(own ?? FakeCloud()),
        friendsRemoteProvider.overrideWithValue(cloud),
        widgetServiceProvider.overrideWithValue(widget),
      ],
    );
    addTearDown(box.dispose);
    box
      ..listen(widgetUpdaterProvider, (_, _) {})
      ..listen(syncProvider, (_, _) {})
      ..listen(friendsPublisherProvider, (_, _) {})
      ..listen(allHabitsProvider, (_, _) {});
  }
  final FakeFriends cloud;
  final Store store;
  final accounts = Accounts();
  final widget = FakeWidget();
  late final ProviderContainer box;

  FriendsController get friends => box.read(friendsProvider.notifier);
  FriendsState get state => box.read(friendsProvider);
  HabitsState get all => box.read(allHabitsProvider);
  List<String> get names => [for (final habit in all.habits) habit.name];
  List<String> get own => [
    for (final habit in box.read(habitsProvider).habits) habit.name,
  ];
  String id(String name) => all.habits.firstWhere((h) => h.name == name).id;
  bool done(String name, [Day? day]) => all.isDone(id(name), day ?? today);

  Future<void> signIn(String who, {String? name}) async {
    accounts.become(who);
    await settle();
    if (name != null) await friends.setName(name);
    await settle();
  }

  Future<void> tap(String name, [Day? day]) async {
    now = now.add(const Duration(seconds: 1));
    await friends.toggle(id(name), day ?? today);
    await settle();
  }

  Future<void> settle() async {
    await pumpEventQueue();
    await friends.sync();
    await pumpEventQueue();
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late FakeFriends cloud;
  setUp(() {
    now = DateTime.utc(2026, 12, 25, 9);
    cloud = FakeFriends();
  });

  /// Ana and Ben, who are friends.
  Future<(Phone, Phone)> pair({FakeCloud? bens}) async {
    final ana = Phone(cloud), ben = Phone(cloud, own: bens);
    await ana.signIn('ana', name: 'Ana');
    await ben.signIn('ben', name: 'Ben');
    expect(await ana.friends.ask(ben.state.profile!.code), Asked.sent);
    await ben.settle();
    await ben.friends.accept(ben.state.asking.single);
    await ana.settle();
    await ben.settle();
    return (ana, ben);
  }

  /// Ana and Ben, both taking part in "Walk".
  Future<(Phone, Phone)> sharing({FakeCloud? bens}) async {
    final (ana, ben) = await pair(bens: bens);
    await ana.friends.share(
      ana.state.accepted.single,
      name: 'Walk',
      icon: 'walk',
    );
    await ana.settle();
    await ben.settle();
    await ben.friends.join(ben.state.offered.single.id);
    await ben.settle();
    await ana.settle();
    return (ana, ben);
  }

  test('a friend code leads to a request, and a yes to totals', () async {
    final ana = Phone(cloud), ben = Phone(cloud);
    await ana.signIn('ana', name: 'Ana');
    await ben.signIn('ben', name: 'Ben');
    await ben.box
        .read(habitsProvider.notifier)
        .add(name: 'Secret', icon: 'star');
    await ben.box.read(habitsProvider.notifier).toggle(ben.id('Secret'), today);
    final code = ben.state.profile!.code;
    expect(await ana.friends.ask('AAAA AAAA'), Asked.unknownCode);
    expect(await ana.friends.ask(ana.state.profile!.code), Asked.yourself);
    expect(await ana.friends.ask(code.toLowerCase()), Asked.sent);
    expect(await ana.friends.ask(code), Asked.waiting);
    await ben.settle();
    expect(ben.state.asking.single.name, 'Ana');
    expect(cloud.people, isEmpty);

    await ben.friends.accept(ben.state.asking.single);
    await ben.settle();
    await ana.friends.refresh();
    await ana.settle();
    final totals = ana.state.totals['ben']!;
    expect(totals.score(today - 6, today), 1);
    expect(totals.streakOn(today), 1);
    expect(totals.streakOn(today + 2), 0);
    expect(totals.toJson().toString(), isNot(contains('Secret')));
  });

  test('a challenge waits for a yes, then counts for both', () async {
    final (ana, ben) = await pair();
    for (final phone in [ana, ben]) {
      await phone.box
          .read(habitsProvider.notifier)
          .add(name: 'Secret', icon: 'star');
    }
    Friend friend(Phone phone) => phone.state.accepted.single;
    await ana.friends.challenge(friend(ana), contest: Contest.done, length: 7);
    await ben.settle();
    expect(ana.state.challenging, isEmpty);
    expect(ben.state.challenging, hasLength(1));
    expect(friend(ben).challenge!.isRecent(today), isFalse);

    await ben.friends.takeChallenge(friend(ben));
    await ana.settle();
    final challenge = friend(ana).challenge!;
    expect(challenge.start, today);
    expect(challenge.last, today + 6);
    expect(challenge.isOn(today + 6), isTrue);
    expect(challenge.isOver(today + 7), isTrue);
    expect(challenge.isRecent(today + 14), isFalse);
    expect(ben.state.challenging, isEmpty);

    await ben.box.read(habitsProvider.notifier).toggle(ben.id('Secret'), today);
    await ben.settle();
    await ana.friends.refresh();
    await ana.settle();
    expect(challenge.scoreOf(ana.state.totals['ben']), 1);
    expect(challenge.scoreOf(null), 0);

    await ana.friends.dropChallenge(friend(ana));
    await ben.settle();
    expect(friend(ben).challenge, isNull);
  });

  test('two people who ask each other become friends', () async {
    final ana = Phone(cloud), ben = Phone(cloud);
    await ana.signIn('ana', name: 'Ana');
    await ben.signIn('ben', name: 'Ben');
    await ana.friends.ask(ben.state.profile!.code);
    expect(await ben.friends.ask(ana.state.profile!.code), Asked.nowFriends);
    await ana.settle();
    expect(ana.state.accepted.single.name, 'Ben');
  });

  test('a shared habit waits for a yes, then counts for both', () async {
    final (ana, ben) = await pair();
    await ana.friends.share(
      ana.state.accepted.single,
      name: 'Walk',
      icon: 'walk',
    );
    await ana.settle();
    await ben.settle();
    expect(ana.names, ['Walk']);
    expect(ben.names, isEmpty);
    await ana.tap('Walk');
    await ben.settle();
    await ben.friends.join(ben.state.offered.single.id);
    await ben.settle();
    expect(ben.names, ['Walk']);
    expect(ben.done('Walk'), isTrue);
    expect(ben.box.read(progressProvider).doneOn(today), 1);
    expect(ben.own, isEmpty);
  });

  test('a shared habit can be ticked on the widget, not undone for a '
      'friend', () async {
    final (ana, ben) = await sharing();
    Future<void> comeBack() async {
      for (final state in [
        AppLifecycleState.inactive,
        AppLifecycleState.resumed,
      ]) {
        TestWidgetsFlutterBinding.instance.handleAppLifecycleStateChanged(
          state,
        );
      }
      await ana.settle();
      await ben.settle();
    }

    ana.widget.tap(ana.id('Walk'), true, today);
    await comeBack();
    expect(ana.done('Walk'), isTrue);
    expect(ben.done('Walk'), isTrue);
    expect(ana.widget.picture['habits'][0]['friends'], isFalse);
    expect(ben.widget.picture['habits'][0]['friends'], isTrue);

    await ben.tap('Walk');
    now = now.add(const Duration(seconds: 1));
    ana.widget.tap(ana.id('Walk'), false, today);
    await comeBack();
    expect(ana.done('Walk'), isTrue);
    expect(ben.done('Walk'), isTrue);
    expect(ana.widget.waiting, isEmpty);
  });

  test('a habit of my own can be shared, and keeps its history', () async {
    final (ana, ben) = await pair();
    await ana.box.read(habitsProvider.notifier).add(name: 'Read', icon: 'book');
    for (var ago = 0; ago < 3; ago++) {
      await ana.box
          .read(habitsProvider.notifier)
          .toggle(ana.id('Read'), today - ago);
    }
    final habit = ana.box.read(habitsProvider).habits.single;
    await ana.friends.shareMine(
      ana.state.accepted.single,
      habit,
      name: 'Read together',
      icon: 'book',
    );
    expect(ana.own, isEmpty);
    expect(ana.names, ['Read together']);
    int streak() =>
        ana.box.read(progressProvider).habitStreak(ana.id('Read together'));
    expect(streak(), 3);
    await ana.settle();
    await ben.settle();

    // Joining counts from that day on, for Ben.
    await ben.friends.join(ben.state.offered.single.id);
    await ben.settle();
    expect(ben.box.read(progressProvider).doneOn(today - 1), 0);
    expect(ben.done('Read together'), isTrue);

    // Stopping gives Ana a copy with everything in it.
    await ben.friends.leave(ben.id('Read together'));
    await ben.settle();
    await ana.settle();
    expect(ana.own, ['Read together']);
    expect(streak(), 3);
  });

  test('sharing a habit keeps its days and place, and only for me', () async {
    final (ana, ben) = await pair();
    final own = ana.box.read(habitsProvider.notifier);
    final gym = await own.add(name: 'Gym', icon: 'run', days: 1 + 4 + 16);
    now = now.add(const Duration(seconds: 1));
    final read = await own.add(name: 'Read', icon: 'book');
    await ana.box.read(marksProvider.notifier).setOrder([read, gym]);
    expect(ana.names, ['Read', 'Gym']);
    await ana.friends.shareMine(
      ana.state.accepted.single,
      ana.all.habits.first,
      name: 'Read',
      icon: 'book',
    );
    await ana.friends.shareMine(
      ana.state.accepted.single,
      ana.all.habits.last,
      name: 'Gym',
      icon: 'run',
    );
    expect(ana.own, isEmpty);
    expect(ana.names, ['Read', 'Gym']);
    expect(ana.all.habits.last.plan.days, 1 + 4 + 16);
    await ana.settle();
    await ben.settle();
    await ben.friends.join(ana.id('Gym'));
    await ben.settle();
    expect(ben.all.habits.single.plan.days, 127);

    // A friend's rest days don't make the streak look over.
    final box = ana.box;
    await ana.friends.leave(ana.id('Read'));
    await ana.tap('Gym');
    now = now.add(const Duration(days: 2));
    box.invalidate(todayProvider);
    await ana.settle();
    await ben.friends.refresh();
    await ben.settle();
    final seen = ben.state.totals['ana']!;
    expect(seen.streakOn(today + 2), 1);
  });

  test('a habit of my own comes back when the friend says no', () async {
    final (ana, ben) = await pair();
    final own = ana.box.read(habitsProvider.notifier);
    await own.add(name: 'Read', icon: 'book');
    await own.toggle(ana.id('Read'), today - 2);
    await ana.friends.shareMine(
      ana.state.accepted.single,
      ana.box.read(habitsProvider).habits.single,
      name: 'Read',
      icon: 'book',
    );
    await ana.settle();
    await ben.settle();
    await ben.friends.leave(ben.state.offered.single.id);
    await ben.settle();
    await ana.settle();
    expect(ana.own, ['Read']);
    expect(ana.done('Read', today - 2), isTrue);
  });

  test('days before joining don’t count for whoever joined later', () async {
    final (ana, ben) = await pair();
    await ana.friends.share(
      ana.state.accepted.single,
      name: 'Walk',
      icon: 'walk',
    );
    await ana.tap('Walk');
    now = now.add(const Duration(days: 1));
    ben.box.read(todayProvider.notifier).refresh();
    await ben.settle();
    await ben.friends.join(ben.state.offered.single.id);
    await ben.settle();
    expect(ben.done('Walk'), isFalse);
    expect(ben.box.read(progressProvider).totalOn(today), 0);
  });

  test('saying no leaves the habit with whoever offered it', () async {
    final (ana, ben) = await pair();
    await ana.friends.share(
      ana.state.accepted.single,
      name: 'Walk',
      icon: 'walk',
    );
    await ana.tap('Walk');
    await ben.settle();
    await ben.friends.leave(ben.state.offered.single.id);
    await ben.settle();
    await ana.settle();
    expect(ana.own, ['Walk']);
    expect(ana.done('Walk'), isTrue);
    expect(ben.names, isEmpty);
    expect(ana.state.mine, isEmpty);
  });

  test('one tick each; undoing asks first and undoes both', () async {
    final (ana, ben) = await sharing();
    await ana.tap('Walk');
    await ben.settle();
    expect(ben.done('Walk'), isTrue);
    expect(ben.friends.needsAsking(ben.id('Walk'), today), isFalse);
    await ben.tap('Walk');
    await ana.settle();
    expect(ana.friends.needsAsking(ana.id('Walk'), today), isTrue);
    await ana.tap('Walk');
    await ben.settle();
    expect([ana.done('Walk'), ben.done('Walk')], everyElement(isFalse));
  });

  test('we can each tick our own, from the day one of us picks it', () async {
    final (ana, ben) = await sharing();
    int score(Phone phone, Day day) =>
        phone.box.read(progressProvider).doneOn(day);
    Future<void> change({required bool apart}) async {
      now = now.add(const Duration(seconds: 1));
      await ana.friends.edit(
        ana.id('Walk'),
        name: 'Walk',
        icon: 'walk',
        apart: apart,
      );
      await ana.settle();
      await ben.settle();
    }

    await ana.tap('Walk');
    await ben.settle();
    now = now.add(const Duration(days: 1));
    for (final phone in [ana, ben]) {
      phone.box.read(todayProvider.notifier).refresh();
    }
    await change(apart: true);
    final next = today + 1;
    await ana.tap('Walk', next);
    await ben.settle();
    // The day before still counts for both.
    expect([score(ana, today), score(ben, today)], [1, 1]);
    expect([score(ana, next), score(ben, next)], [1, 0]);
    expect(ben.state.mine.single.doneBy('ana', next), isTrue);
    expect(ben.widget.picture['habits'][0]['friends'], isFalse);

    // Undoing leaves the friend's tick alone, without asking.
    await ben.tap('Walk', next);
    await ana.settle();
    expect(ana.friends.needsAsking(ana.id('Walk'), next), isFalse);
    await ana.tap('Walk', next);
    await ben.settle();
    expect([score(ana, next), score(ben, next)], [0, 1]);

    // Changing my mind on the same day, more than once.
    for (final apart in [false, true, false]) {
      await change(apart: apart);
      expect([score(ana, next), score(ben, next)], [apart ? 0 : 1, 1]);
    }
    expect(cloud.habits.values.single.switched, [next, next]);
    await change(apart: true);

    // A copy keeps only what counted for whoever has it.
    final reopened = Phone(cloud, store: ana.store);
    expect(reopened.state.mine.single.isApart(next), isTrue);
    await ben.friends.leave(ben.id('Walk'));
    await ben.settle();
    await ana.settle();
    expect(ana.own, ['Walk']);
    expect([ana.done('Walk'), ana.done('Walk', next)], [true, false]);
  });

  test('a habit can start with each ticking their own', () async {
    final (ana, ben) = await pair();
    await ana.box.read(habitsProvider.notifier).add(name: 'Read', icon: 'book');
    await ana.friends.shareMine(
      ana.state.accepted.single,
      ana.box.read(habitsProvider).habits.single,
      name: 'Read',
      icon: 'book',
      apart: true,
    );
    await ana.friends.share(
      ana.state.accepted.single,
      name: 'Walk',
      icon: 'walk',
      apart: true,
    );
    await ana.settle();
    await ben.settle();
    for (final habit in ben.state.offered.toList()) {
      await ben.friends.join(habit.id);
    }
    await ben.settle();
    await ana.settle();
    await ana.tap('Read');
    await ben.tap('Walk');
    await ana.settle();
    await ben.settle();
    expect([ana.done('Read'), ana.done('Walk')], [true, false]);
    expect([ben.done('Read'), ben.done('Walk')], [false, true]);
  });

  test('a habit shared before this choice stays as it was', () {
    final old = SharedHabit(
      id: 'x',
      pair: 'a_b',
      name: 'Walk',
      icon: 'walk',
      madeBy: 'a',
      joined: {'a': today, 'b': today},
      changedAt: '1',
    );
    expect(old.habitJson().containsKey('switched'), isFalse);
    final read = SharedHabit.fromJson('a_b', old.habitJson(), const [])!;
    expect(read.isApart(today + 100), isFalse);
  });

  test('taking back only my own tick leaves the friend’s', () async {
    final (ana, ben) = await sharing();
    await ana.tap('Walk');
    await ana.tap('Walk');
    await ben.settle();
    expect(ben.done('Walk'), isFalse);
    await ben.tap('Walk');
    await ana.settle();
    expect(ana.done('Walk'), isTrue);
  });

  test('ticks made offline arrive later, and the later tap wins', () async {
    final (ana, ben) = await sharing();
    cloud.offline = true;
    await ana.tap('Walk');
    expect(ana.done('Walk'), isTrue);
    expect(ana.state.offline, isTrue);
    // The app is closed and opened again before the connection returns.
    final reopened = Phone(cloud, store: ana.store);
    expect(reopened.done('Walk'), isTrue);
    cloud.offline = false;
    await reopened.signIn('ana');
    await reopened.settle();
    await ben.settle();
    expect(ben.done('Walk'), isTrue);
  });

  test('stopping to share leaves the friend a copy with its history', () async {
    final own = FakeCloud();
    final (ana, ben) = await sharing(bens: own);
    await ben.tap('Walk');
    await ana.settle();
    await ana.friends.leave(ana.id('Walk'));
    await ana.settle();
    await ben.settle();
    expect(ana.names, isEmpty);
    expect(ben.own, ['Walk']);
    expect(ben.done('Walk'), isTrue);
    // From now on it is synced like any habit of Ben's.
    await ben.box.read(syncProvider.notifier).sync();
    final tablet = Phone(cloud, own: own);
    await tablet.signIn('ben');
    await tablet.box.read(syncProvider.notifier).sync();
    expect(tablet.own, ['Walk']);
    expect(tablet.done('Walk'), isTrue);
    // It isn't taken in a second time after being deleted.
    await ben.box.read(habitsProvider.notifier).delete(ben.id('Walk'));
    await ben.friends.refresh();
    await ben.settle();
    expect(ben.names, isEmpty);
  });

  test('deleting the account leaves no shared habit behind in it', () async {
    final own = FakeCloud();
    final (ana, ben) = await sharing(bens: own);
    final sync = ben.box.read(syncProvider.notifier);
    await sync.hold(
      () => ben.friends.hold(() async {
        await cloud.remove(ben.state.accepted.single.pair);
        await ben.settle();
        expect(ben.own, ['Walk']);
        await sync.sync();
        expect(own.rows(SyncTable.habits), isEmpty);
        ben.accounts.become(null);
      }),
    );
    await sync.sync();
    expect(own.rows(SyncTable.habits), isEmpty);
    await ana.settle();
    expect(ana.own, ['Walk']);
  });

  test('syncing goes on when deleting the account fails', () async {
    final own = FakeCloud();
    final (_, ben) = await sharing(bens: own);
    final sync = ben.box.read(syncProvider.notifier);
    await expectLater(
      sync.hold(
        () => ben.friends.hold(() async {
          await cloud.remove(ben.state.accepted.single.pair);
          await ben.settle();
          throw AccountProblem.offline;
        }),
      ),
      throwsA(AccountProblem.offline),
    );
    await sync.sync();
    expect(own.rows(SyncTable.habits).single['name'], 'Walk');
  });

  test('both stopping at the same time doesn’t get stuck', () async {
    final (ana, ben) = await sharing();
    cloud.offline = true;
    await ana.friends.leave(ana.id('Walk'));
    await ben.friends.leave(ben.id('Walk'));
    await ana.settle();
    cloud.offline = false;
    await ana.settle();
    await ben.settle();
    expect([...ana.names, ...ben.names], isEmpty);
    expect(ben.state.offline, isFalse);
  });

  test(
    'removing a friend: both keep their habits, and the code changes',
    () async {
      final (ana, ben) = await sharing();
      await ana.tap('Walk');
      await ben.settle();
      final code = ana.state.profile!.code;
      await ana.friends.remove(ana.state.accepted.single);
      await ana.settle();
      await ben.settle();
      for (final phone in [ana, ben]) {
        expect(phone.state.friends, isEmpty);
        expect(phone.state.totals, isEmpty);
        expect(phone.own, ['Walk']);
        expect(phone.done('Walk'), isTrue);
      }
      expect(await ben.friends.ask(code), Asked.unknownCode);
    },
  );

  test('without a connection friends and shared habits stay', () async {
    final (ana, _) = await sharing();
    cloud.offline = true;
    final reopened = Phone(cloud, store: ana.store);
    await reopened.signIn('ana');
    expect(reopened.names, ['Walk']);
    expect(reopened.own, isEmpty);
    expect(reopened.state.accepted.single.name, 'Ben');
  });

  test('a snooze arrives, once a day', () async {
    final (ana, ben) = await sharing();
    await ana.friends.snooze(ana.state.mine.single);
    await ben.settle();
    final habit = ben.state.mine.single;
    expect(ben.state.isSnoozed(habit, today), isTrue);
    expect(ben.state.isSnoozed(habit, today + 1), isFalse);
    expect(ana.state.accepted.single.snoozeTo?.day, today.key);
  });

  test('another account on the same phone sees none of it', () async {
    final (ana, _) = await sharing();
    await ana.accounts.signOut();
    await pumpEventQueue();
    expect(ana.names, ['Walk']);
    final before = {...cloud.people};
    await ana.signIn('eve');
    expect(ana.box.read(syncProvider), SyncStatus.otherAccount);
    expect(ana.state.active, isFalse);
    expect(cloud.people.keys, before.keys);
    await ana.box.read(syncProvider.notifier).useThisAccount();
    await ana.settle();
    expect(ana.names, isEmpty);
    expect(ana.state.friends, isEmpty);
  });

  test('damaged rows from the account are skipped', () {
    expect(SharedHabit.fromJson('a_b', {'id': 'x', 'name': 3}, []), isNull);
    final habit = SharedHabit.fromJson(
      'a_b',
      {
        'id': 'x', 'name': 'Walk', 'icon': 'walk', 'made_by': 'a', //
        'joined': {'a': 'soon', 'b': '2026-12-25'}, 'left_by': '',
        'changed_at': '1',
      },
      [
        {
          'habit_id': 'x',
          'year': '2026',
          'days': {
            '12-25': {
              'a': {'done': true, 'at': '1'},
              'b': 7,
            },
            'never': 1,
          },
        },
      ],
    )!;
    expect(habit.joined.keys, ['b']);
    expect(habit.daysFor('b'), {today});
    expect(Totals.fromJson({'name': 'x'}), isNull);
  });

  group('on screen', () {
    Future<Accounts> open(
      WidgetTester tester, {
      Shop? shop,
      String? as,
      double text = 1,
      Size size = const Size(390, 844),
      ThemeMode theme = ThemeMode.light,
    }) async {
      tester.view.physicalSize = size * 3;
      tester.view.devicePixelRatio = 3;
      tester.platformDispatcher.textScaleFactorTestValue = text;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearAllTestValues);
      final accounts = Accounts();
      if (as != null) accounts.current = (id: as, email: '$as@x.com');
      await tester.pumpWidget(
        ProviderScope(
          key: UniqueKey(),
          overrides: [
            storeProvider.overrideWithValue(
              MemoryStore({
                'welcomed': true,
                'theme_mode': theme == ThemeMode.dark ? 'Dark' : 'Light',
                'perfect_day_seen': today.key,
              }),
            ),
            nowProvider.overrideWithValue(() => now),
            accountServiceProvider.overrideWithValue(accounts),
            syncRemoteProvider.overrideWithValue(FakeCloud()),
            friendsRemoteProvider.overrideWithValue(cloud),
            shopProvider.overrideWithValue(shop),
          ],
          child: const LifestreakApp(),
        ),
      );
      await tester.pumpAndSettle();
      return accounts;
    }

    Future<void> tap(WidgetTester tester, Finder what) async {
      if (what.evaluate().isEmpty) {
        await tester.scrollUntilVisible(
          what,
          150,
          scrollable: find
              .byWidgetPredicate(
                (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
              )
              .hitTestable()
              .first,
        );
      }
      await tester.ensureVisible(what);
      await tester.pumpAndSettle();
      await tester.tap(what);
      await tester.pumpAndSettle(const Duration(seconds: 1));
    }

    /// The button may be scrolled out of view.
    Future<void> back(WidgetTester tester) async {
      Navigator.of(tester.element(find.byType(Scaffold).last)).pop();
      await tester.pumpAndSettle();
    }

    Finder label(Pattern text) => find.bySemanticsLabel(text);

    /// Ben has an account elsewhere, and is friends with Ana.
    void ben({bool shares = false, bool ticked = false}) {
      cloud
        ..profiles['ana'] = (name: 'Ana', code: 'AAAA2222')
        ..profiles['ben'] = (name: 'Ben', code: 'BBBB2222')
        ..people['ben'] = Totals(
          name: 'Ben',
          from: today - 6,
          done: const [2, 2, 2, 2, 2, 2, 2],
          total: const [2, 2, 2, 2, 2, 2, 2],
          streak: 7,
          best: 31,
          lastActive: today,
        )
        .._set(
          'ana_ben',
          names: {'ana': 'Ana', 'ben': 'Ben'},
          askedBy: 'ben',
          accepted: true,
        );
      if (!shares) return;
      cloud.habits['s_1'] = SharedHabit(
        id: 's_1',
        pair: 'ana_ben',
        name: 'Walk',
        icon: 'walk',
        madeBy: 'ben',
        joined: {'ben': today - 3, 'ana': today - 3},
        changedAt: '2026',
        ticks: {
          if (ticked) today: {'ben': (done: true, at: '2026')},
        },
      );
    }

    testWidgets('from no account to a first request', (tester) async {
      final accounts = await open(tester);
      await tap(tester, label('Friends'));
      expect(find.text('Sign in or create one'), findsOne);
      cloud.profiles['ben'] = (name: 'Ben', code: 'BBBB2222');
      accounts.become('ana');
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'Ana');
      await tap(tester, find.text('Save'));
      await tap(tester, find.text('Add a friend'));
      await tester.enterText(find.byType(TextField), 'bbbb');
      await tap(tester, find.text('Ask to be friends'));
      expect(find.text('A friend code has 8 letters and numbers.'), findsOne);
      await tester.enterText(find.byType(TextField), 'bbbb 2222');
      await tap(tester, find.text('Ask to be friends'));
      expect(find.textContaining('Sent.'), findsOne);
      await tap(tester, label('Back'));
      expect(find.text('Waiting for Ben to say yes'), findsOne);
      await tap(tester, find.text('Cancel'));
      expect(find.text('Waiting for Ben to say yes'), findsNothing);
      expect(cloud.pairs, isEmpty);
    });

    testWidgets('friends come with Pro, and stay when it ends', (tester) async {
      cloud.profiles['ana'] = (name: 'Ana', code: 'AAAA2222');
      await open(tester, as: 'ana', shop: _NoPro());
      await tap(tester, label('Friends'));
      await tap(tester, find.text('See Pro'));
      expect(find.text('Three is a start.\nGo unlimited.'), findsOne);
      await tap(tester, label('Close'));
      ben(shares: true);
      await tester.pumpAndSettle(const Duration(seconds: 1));
      expect(find.text('Ben leads'), findsOne);
      expect(find.text('You and Ben'), findsOne);
    });

    testWidgets('accept, compare and remove', (tester) async {
      cloud
        ..profiles['ana'] = (name: 'Ana', code: 'AAAA2222')
        .._set('ana_ben', names: {'ana': 'Ana', 'ben': 'Ben'}, askedBy: 'ben');
      await open(tester, as: 'ana');
      await tap(tester, label('Friends, 1 waiting for you'));
      expect(find.text('Ben wants to be friends'), findsOne);
      await tap(tester, find.text('Accept'));
      expect(cloud.pairs['ana_ben']!('ana').accepted, isTrue);
      ben();
      await tester.pumpAndSettle(const Duration(seconds: 1));
      await tester.drag(find.byType(PageView), const Offset(400, 0));
      await tester.pumpAndSettle();
      await tap(tester, label('Friends'));
      await tap(tester, label('Ben, 14 points. Compare'));
      expect(find.text('Ben is 14 ahead'), findsOne);
      await tap(tester, label('Day'));
      expect(find.text('Ben is 2 ahead'), findsOne);
      await tap(tester, label('Quarter'));
      expect(find.textContaining('Ben is'), findsOne);
      await tap(tester, find.text('See every day'));
      expect(find.text('2 of 2 habits'), findsOne);
      for (final tab in ['You', 'Week', 'Month', 'Quarter', 'Year']) {
        await tap(tester, label(tab));
      }
      await back(tester);
      await tap(tester, find.text('Remove friend'));
      await tap(tester, find.text('Remove'));
      expect(find.text('Bring a friend'), findsOne);
      expect(cloud.pairs, isEmpty);
    });

    testWidgets('challenge a friend, and answer a challenge', (tester) async {
      ben();
      await open(tester, as: 'ana');
      FriendChallenge? now() => cloud.pairs['ana_ben']!('ana').challenge;
      await tap(tester, label('Friends'));
      await tap(tester, label(RegExp('^Ben, .*Compare')));
      await tap(tester, find.text('Challenge Ben'));
      await tap(tester, find.text('Reach a number together'));
      await tap(tester, label('Less'));
      await tap(tester, find.text('Send to Ben'));
      expect(now()!.contest, Contest.together);
      // One less than every habit, every day.
      expect(now()!.target, 13);
      expect(find.textContaining('waiting for Ben to say yes'), findsOne);
      await tap(tester, find.text('Cancel'));
      expect(now(), isNull);
      await back(tester);

      cloud._again(
        'ana_ben',
        challenge: (
          const FriendChallenge(contest: Contest.done, length: 7, by: 'ben'),
        ),
      );
      await tester.pumpAndSettle(const Duration(seconds: 1));
      expect(label('Friends, 1 waiting for you'), findsOne);
      expect(find.text('Ben challenges you'), findsOne);
      await tap(tester, find.text('You’re on'));
      expect(now()!.start, today);
      expect(
        label(
          'Challenge with Ben, Most habits done. 7 days left. '
          'You 0, Ben 2. Ben is 2 ahead',
        ),
        findsOne,
      );
      await tap(tester, label(RegExp('^Challenge with Ben')));
      await tap(tester, find.text('End it early'));
      await tap(tester, find.text('End it'));
      expect(now(), isNull);
      expect(find.text('Challenge Ben'), findsOne);
    });

    testWidgets('a shared habit on Today and its own page', (tester) async {
      ben(shares: true, ticked: true);
      await open(tester, as: 'ana');
      expect(find.text('Done by Ben, counts for both'), findsOne);
      await tap(tester, find.text('Walk'));
      expect(cloud.habits['s_1']!.doneBy('ana', today), isTrue);
      await tap(tester, find.text('Walk'));
      expect(find.text('You both ticked this. Undo it for both?'), findsOne);
      await tap(tester, find.text('Keep it'));
      expect(cloud.habits['s_1']!.isDone(today), isTrue);
      await tap(tester, find.text('Walk'));
      await tap(tester, find.text('Undo'));
      expect(cloud.habits['s_1']!.isDone(today), isFalse);

      await tap(tester, label('Friends'));
      await tap(tester, find.text('Open shared habits'));
      expect(find.text('Not done yet'), findsOne);
      await tap(tester, find.text('Snooze Ben'));
      expect(find.text('Snooze sent'), findsOne);
      expect(cloud.pairs['ana_ben']!('ben').snoozeFrom?.habit, 's_1');
    });

    testWidgets('pick that we each tick our own', (tester) async {
      ben(shares: true, ticked: true);
      await open(tester, as: 'ana');
      await tester.longPress(find.text('Walk'));
      await tester.pumpAndSettle();
      await tap(tester, label('We each tick our own'));
      expect(find.textContaining('Earlier days stay as they are'), findsOne);
      await tap(tester, find.text('Save'));
      expect(cloud.habits['s_1']!.switched, [today]);
      expect(find.text('Done by Ben, your turn'), findsOne);
      await tap(tester, label('Friends'));
      final row = label('Walk today. You: not done. Ben: done');
      await tester.scrollUntilVisible(
        row,
        100,
        scrollable: find.byType(Scrollable).hitTestable().last,
      );
      await tap(tester, find.text('Open shared habits'));
      expect(find.text('Done by Ben, not by you'), findsOne);
      // Ben is done, so there is nothing to remind them of.
      expect(find.text('Snooze Ben'), findsNothing);
      await tap(tester, find.text('Walk'));
      expect(find.text('Done by Ben and you'), findsOne);
      await tap(tester, find.text('Walk'));
      expect(cloud.habits['s_1']!.doneBy('ben', today), isTrue);
      expect(cloud.habits['s_1']!.doneBy('ana', today), isFalse);
    });

    testWidgets('make a shared habit, then stop sharing it', (tester) async {
      ben();
      await open(tester, as: 'ana');
      await tap(tester, label('New habit'));
      await tester.enterText(find.byType(TextField), 'Swim');
      await tap(tester, find.text('Me and Ben'));
      await tap(tester, find.text('Create habit'));
      expect(cloud.habits.values.single.name, 'Swim');
      expect(find.text('Start a streak with Ben'), findsOne);
      await tester.longPress(find.text('Swim'));
      await tester.pumpAndSettle();
      await tap(tester, find.text('Stop sharing'));
      expect(find.textContaining('Ben keeps it'), findsOne);
      await tap(tester, find.text('Stop sharing').last);
      expect(find.text('Swim'), findsNothing);
      expect(cloud.habits.values.single.leftBy, 'ana');
    });

    testWidgets('share a habit that is already there', (tester) async {
      ben();
      await open(tester, as: 'ana');
      await tap(tester, label('New habit'));
      await tester.enterText(find.byType(TextField), 'Swim');
      await tap(tester, find.text('Create habit'));
      expect(cloud.habits, isEmpty);
      await tester.longPress(find.text('Swim'));
      await tester.pumpAndSettle();
      await tap(tester, find.text('Me and Ben'));
      expect(find.textContaining('Ben will be asked to join'), findsOne);
      await tap(tester, find.text('Save'));
      await tester.pumpAndSettle(const Duration(seconds: 1));
      expect(find.text('Swim'), findsOne);
      expect(cloud.habits.values.single.name, 'Swim');
    });

    for (final (theme, text) in [
      (ThemeMode.light, 1.0),
      (ThemeMode.dark, 2.0),
    ]) {
      testWidgets('small phone, text at ${text}x, no overflow', (tester) async {
        ben(shares: true);
        cloud.habits['s_2'] = SharedHabit(
          id: 's_2',
          pair: 'ana_ben',
          name: 'A habit with quite a long name, forty l',
          switched: [today - 1],
          icon: 'pot',
          madeBy: 'ben',
          joined: {'ben': today},
          changedAt: '2026',
        );
        await open(
          tester,
          as: 'ana',
          text: text,
          size: const Size(320, 568),
          theme: theme,
        );
        await tap(tester, label(RegExp('^Friends')));
        await tap(tester, find.text('Join'));
        await tap(tester, find.text('Open shared habits'));
        await tap(tester, find.text('Share another habit'));
        await tap(tester, label('We each tick our own'));
        await back(tester);
        await back(tester);
        await tester.drag(
          find.text('Open shared habits'),
          const Offset(0, 3000),
        );
        await tester.pumpAndSettle();
        await tap(tester, label(RegExp('^Ben, .*Compare')));
        await tap(tester, find.text('See every day'));
        await back(tester);
        for (final (contest, start) in [
          (Contest.together, null),
          (Contest.perfect, today - 3),
          (Contest.together, today - 20),
        ]) {
          cloud._again(
            'ana_ben',
            challenge: (
              FriendChallenge(
                contest: contest,
                length: 14,
                by: 'ben',
                target: 120,
                start: start,
              ),
            ),
          );
          await tester.pumpAndSettle(const Duration(seconds: 1));
          if (start == today - 3) {
            await tap(tester, find.text('End it early'));
          }
        }
        expect(find.textContaining('may still come in'), findsNothing);
        await tap(tester, find.text('New challenge'));
        await tap(tester, label(RegExp('^Reach a number together')));
        await back(tester);
        await tap(tester, find.text('Remove friend'));
        await back(tester);
        await tap(tester, find.text('Add a friend'));
        await tap(tester, find.textContaining('Friends see you as'));
      });
    }
  });
}

class _NoPro implements Shop {
  @override
  Stream<void> get changes => const Stream.empty();
  @override
  Future<String?> price() async => r'$9.99';
  @override
  Future<bool> owned() async => false;
  @override
  Future<BuyResult> buy() async => BuyResult.cancelled;
  @override
  Future<bool> restore() async => false;
  @override
  bool get canManage => false;
  @override
  Future<void> manage() async {}
}
