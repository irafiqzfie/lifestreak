import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/clock.dart';
import '../../core/day.dart';
import '../../core/plan.dart';
import '../../core/store.dart';
import '../account/account_service.dart';
import '../habits/habit.dart';
import '../habits/habits_controller.dart';
import '../moments/marks.dart';
import '../sync/sync_controller.dart';
import '../titles/titles.dart';
import 'friend.dart';
import 'friend_challenge.dart';
import 'friends_remote.dart';

@immutable
class FriendsState {
  const FriendsState({
    this.me,
    this.active = false,
    this.loaded = false,
    this.offline = false,
    this.profile,
    this.friends = const [],
    this.shared = const {},
    this.totals = const {},
  });

  /// The account these belong to. Stays after signing out.
  final String? me;

  /// Whether that account is signed in.
  final bool active;

  /// Whether the account's own profile and friends have arrived.
  final bool loaded;

  /// The last try to reach the account failed.
  final bool offline;
  final Profile? profile;
  final List<Friend> friends;

  /// Every shared habit by id, also ones that ended or wait for a yes.
  final Map<String, SharedHabit> shared;

  /// What friends have done, by account.
  final Map<String, Totals> totals;

  Iterable<Friend> get accepted => friends.where((f) => f.accepted);
  Iterable<Friend> get asking =>
      friends.where((f) => !f.accepted && !f.askedByMe);

  Friend? friendOf(SharedHabit habit) =>
      friends.where((f) => f.pair == habit.pair).firstOrNull;

  String nameOf(Friend friend) => totals[friend.id]?.name ?? friend.name;

  bool _isOpen(SharedHabit habit) =>
      habit.leftBy.isEmpty && (friendOf(habit)?.accepted ?? false);

  /// The shared habits I take part in.
  Iterable<SharedHabit> get mine =>
      shared.values.where((h) => _isOpen(h) && h.joined.containsKey(me));

  /// Habits a friend wants to share, waiting for my answer.
  Iterable<SharedHabit> get offered =>
      shared.values.where((h) => _isOpen(h) && !h.joined.containsKey(me));

  /// Friends whose challenge waits for my answer.
  Iterable<Friend> get challenging => accepted.where(
    (f) => switch (f.challenge) {
      final c? => c.start == null && c.by != me,
      null => false,
    },
  );

  /// Whether [habit]'s friend sent a reminder about it on [day].
  bool isSnoozed(SharedHabit habit, Day day) {
    final snooze = friendOf(habit)?.snoozeFrom;
    return snooze?.habit == habit.id && snooze?.day == day.key;
  }

  FriendsState copyWith({
    bool? loaded,
    bool? offline,
    Profile? profile,
    List<Friend>? friends,
    Map<String, SharedHabit>? shared,
    Map<String, Totals>? totals,
  }) => FriendsState(
    me: me,
    active: active,
    loaded: loaded ?? this.loaded,
    offline: offline ?? this.offline,
    profile: profile ?? this.profile,
    friends: friends ?? this.friends,
    shared: shared ?? this.shared,
    totals: totals ?? this.totals,
  );
}

/// The signed-in account, unless the habits here belong to another one.
final friendAccountProvider = Provider<String?>((ref) {
  final other = ref.watch(
    syncProvider.select((status) => status == SyncStatus.otherAccount),
  );
  return other ? null : ref.watch(accountProvider)?.id;
});

/// Gives friends my totals whenever they change.
final friendsPublisherProvider = Provider<void>((ref) {
  final name = ref.watch(
    friendsProvider.select(
      (s) => s.active && s.accepted.isNotEmpty ? s.profile?.name : null,
    ),
  );
  if (name == null) return;
  final totals = Totals.of(
    ref.watch(progressProvider),
    name,
    title: ref.watch(wornTitleProvider)?.title ?? '',
  );
  scheduleMicrotask(() {
    if (ref.mounted) ref.read(friendsProvider.notifier).publish(totals);
  });
});

final friendsProvider = NotifierProvider<FriendsController, FriendsState>(
  FriendsController.new,
);

/// Friends, and the habits shared with them.
///
/// Everything is kept on the device as well, so shared habits work offline.
/// Ticks carry the time they were made and the later one counts, on both
/// phones, whichever arrives first.
class FriendsController extends Notifier<FriendsState> {
  static const _key = 'friends';

  /// Changes to send, as `<habit>/<day>` or `<habit>/`, each with its time.
  final _waiting = <String, String>{};

  /// What each pair was last fetched at.
  final _fetched = <String, String>{};
  StreamSubscription<List<Friend>>? _listening;
  Timer? _soon;
  Future<void>? _running;
  bool _again = false, _held = false, _wantTotals = true;
  Totals? _toPublish;
  String? _published;

  Store get _store => ref.read(storeProvider);
  FriendsRemote get _remote => ref.read(friendsRemoteProvider)!;
  String get _now => ref.read(nowProvider)().toUtc().toIso8601String();

  @override
  FriendsState build() {
    final remote = ref.watch(friendsRemoteProvider);
    final account = ref.watch(friendAccountProvider);
    _waiting.clear();
    _fetched.clear();
    _published = null;
    _held = false;
    _wantTotals = true;
    var saved = _read();
    if (account != null && saved.me != account) {
      // Someone else's friends have no place here.
      _waiting.clear();
      if (saved.me != null) unawaited(_store.remove(_key));
      saved = FriendsState(me: account);
    }
    if (remote == null || account == null) return saved;

    final lifecycle = AppLifecycleListener(onResume: refresh);
    ref.onDispose(() {
      lifecycle.dispose();
      _soon?.cancel();
      unawaited(_listening?.cancel());
      _listening = null;
    });
    scheduleMicrotask(refresh);
    return FriendsState(
      me: account,
      active: true,
      profile: saved.profile,
      friends: saved.friends,
      shared: saved.shared,
      totals: saved.totals,
    );
  }

  FriendsState _read() {
    final saved = _store.read(_key);
    if (saved is! String) return const FriendsState();
    try {
      final data = jsonDecode(saved) as Map<String, dynamic>;
      _waiting.addAll((data['waiting'] as Map).cast<String, String>());
      return FriendsState(
        me: data['me'] as String?,
        profile: switch (data['profile']) {
          {'name': String name, 'code': String code} => (
            name: name,
            code: code,
          ),
          _ => null,
        },
        friends: [
          for (final item in data['friends'] as List)
            Friend.fromJson(item as Map<String, dynamic>),
        ],
        shared: {
          for (final item in data['shared'] as List)
            if (SharedHabit.fromJson(
                  item['pair'] as String,
                  item['habit'] as Map,
                  (item['years'] as List).cast<Map<dynamic, dynamic>>(),
                )
                case final habit?)
              habit.id: habit,
        },
        totals: {
          for (final MapEntry(:key, :value) in (data['totals'] as Map).entries)
            if (Totals.fromJson(value as Map) case final totals?)
              key as String: totals,
        },
      );
    } catch (error) {
      // Everything but unsent changes comes back from the account.
      debugPrint('Friends could not be read: $error');
      _waiting.clear();
      return const FriendsState();
    }
  }

  Future<void> _save() => _store.write(
    _key,
    jsonEncode({
      'me': state.me,
      if (state.profile case final profile?)
        'profile': {'name': profile.name, 'code': profile.code},
      'friends': [for (final friend in state.friends) friend.toJson()],
      'shared': [for (final habit in state.shared.values) habit.toJson()],
      'totals': {
        for (final MapEntry(:key, :value) in state.totals.entries)
          key: value.toJson(),
      },
      'waiting': _waiting,
    }),
  );

  /// Forgets everything here. The account keeps its copy.
  Future<void> clear() async {
    await _store.remove(_key);
    ref.invalidateSelf();
  }

  // Shared habits

  Future<void> _change(SharedHabit habit, {Iterable<Day> days = const []}) {
    final now = _now;
    state = state.copyWith(shared: {...state.shared, habit.id: habit});
    _waiting['${habit.id}/'] = now;
    for (final day in days) {
      _waiting['${habit.id}/${day.key}'] = now;
    }
    _syncSoon();
    return _save();
  }

  String _newId() =>
      's_${ref.read(nowProvider)().microsecondsSinceEpoch}'
      '_${Random().nextInt(1 << 30)}';

  /// Offers [friend] a new habit, and gives back its id. It counts on [days]
  /// for me; the friend picks their own. With [apart] we each tick our own.
  Future<String> share(
    Friend friend, {
    required String name,
    required String icon,
    int days = HabitPlan.all,
    bool apart = false,
  }) async {
    final id = _newId();
    final plan = ref
        .read(marksProvider.notifier)
        .setPlan(id, HabitPlan.of(days));
    await _change(
      SharedHabit(
        id: id,
        pair: friend.pair,
        name: name.trim(),
        icon: icon,
        madeBy: state.me!,
        joined: {state.me!: ref.read(todayProvider)},
        changedAt: _now,
        switched: _from(ref.read(todayProvider), apart: apart),
      ),
    );
    await plan;
    return id;
  }

  /// Starts a day early, as it may still be yesterday where the friend is.
  static List<Day> _from(Day start, {required bool apart}) => [
    if (apart) start - 1,
  ];

  /// Shares a habit of my own from now on, with the days it was done. It keeps
  /// its streak, and comes back to me if the friend says no. Gives back its
  /// new id.
  Future<String> shareMine(
    Friend friend,
    Habit habit, {
    required String name,
    required String icon,
    bool apart = false,
  }) async {
    final days = ref.read(habitsProvider).logs[habit.id] ?? const <Day>{};
    final at = _now;
    // A new id, as the account never takes a deleted one back.
    final id = _newId();
    final start = days.fold(habit.created, (a, b) => a < b ? a : b);
    final moved = ref.read(marksProvider.notifier).replaceHabit(habit.id, id);
    await _change(
      SharedHabit(
        id: id,
        pair: friend.pair,
        name: name.trim(),
        icon: icon,
        madeBy: state.me!,
        joined: {state.me!: start},
        changedAt: at,
        switched: _from(start, apart: apart),
        ticks: {
          for (final day in days) day: {state.me!: (done: true, at: at)},
        },
      ),
      days: days,
    );
    // Only once the shared one is saved, so nothing can get lost.
    await moved;
    await ref.read(habitsProvider.notifier).delete(habit.id);
    return id;
  }

  Future<void> join(String id) {
    final habit = state.shared[id]!;
    return _change(
      habit.copyWith(
        joined: {...habit.joined, state.me!: ref.read(todayProvider)},
      ),
    );
  }

  /// With [apart] given, we each tick our own from today on, or one tick counts
  /// for both again.
  Future<void> edit(
    String id, {
    required String name,
    required String icon,
    bool? apart,
  }) {
    final habit = state.shared[id]!;
    final Day today = ref.read(todayProvider);
    final counted = apart == null || apart == habit.isApart(today)
        ? habit
        : habit.switchedOn(today);
    return _change(
      counted.copyWith(name: name.trim(), icon: icon, changedAt: _now),
    );
  }

  /// Stops sharing, or says no to a habit someone offered. The friend keeps
  /// it, with its history, as a habit of their own.
  Future<void> leave(String id) async {
    await _change(state.shared[id]!.copyWith(leftBy: state.me));
    await ref.read(marksProvider.notifier).forgetHabit(id);
  }

  Future<void> leaveAll() async {
    for (final habit in state.mine.toList()) {
      await leave(habit.id);
    }
  }

  /// Whether undoing [day] would also undo the friend's own tick.
  bool needsAsking(String id, Day day) {
    final habit = state.shared[id]!;
    return !habit.isApart(day) &&
        habit.doneBy(state.me!, day) &&
        (habit.ticks[day]?.entries.any(
              (e) => e.key != state.me && e.value.done,
            ) ??
            false);
  }

  /// Ticks for me, or takes my tick back. Where both ticked, taking it back
  /// does so for both, unless we each tick our own.
  Future<void> toggle(String id, Day day) {
    final habit = state.shared[id]!, at = _now;
    final undo = habit.doneBy(state.me!, day), apart = habit.isApart(day);
    return _change(
      habit.copyWith(
        ticks: {
          ...habit.ticks,
          day: {
            for (final MapEntry(key: person, value: tick)
                in (habit.ticks[day] ?? const <String, Tick>{}).entries)
              person: undo && !apart && tick.done
                  ? (done: false, at: at)
                  : tick,
            state.me!: (done: !undo, at: at),
          },
        },
      ),
      days: [day],
    );
  }

  // Friends. These need a connection, and throw when there is none.

  // Without I, O, 0 and 1, which are easy to mix up.
  static const _codeLetters = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';

  static String newCode() {
    final random = Random.secure();
    return [
      for (var i = 0; i < 8; i++)
        _codeLetters[random.nextInt(_codeLetters.length)],
    ].join();
  }

  /// The letters of a code, however it was typed.
  static String cleanCode(String text) =>
      text.toUpperCase().replaceAll(RegExp('[^A-Z0-9]'), '');

  Future<void> setName(String name) =>
      _setProfile((name: name.trim(), code: state.profile?.code ?? newCode()));

  Future<void> _setProfile(Profile profile) async {
    await _remote.saveProfile(state.me!, profile, oldCode: state.profile?.code);
    if (!ref.mounted) return;
    state = state.copyWith(profile: profile);
    await _save();
  }

  Future<Asked> ask(String code) =>
      _remote.ask(state.me!, state.profile!, cleanCode(code));

  Future<void> accept(Friend friend) => _remote.accept(friend.pair);

  /// Ends the friendship. My code changes too, so they can't ask again
  /// unless I give them the new one.
  Future<void> remove(Friend friend) async {
    await _remote.remove(friend.pair);
    if (!ref.mounted || state.profile == null) return;
    try {
      await _setProfile((name: state.profile!.name, code: newCode()));
    } catch (error) {
      debugPrint('The code could not be changed: $error');
    }
  }

  Future<void> snooze(SharedHabit habit) => _remote.snooze(
    state.me!,
    habit.pair,
    (habit: habit.id, day: ref.read(todayProvider).key),
  );

  /// Asks a friend for a challenge, in place of the one before it.
  Future<void> challenge(
    Friend friend, {
    required Contest contest,
    required int length,
    int target = 0,
  }) => _remote.setChallenge(
    friend.pair,
    FriendChallenge(
      contest: contest,
      length: length,
      target: target,
      by: state.me!,
    ),
  );

  /// Says yes to a friend's challenge, which starts it today.
  Future<void> takeChallenge(Friend friend) => _remote.setChallenge(
    friend.pair,
    friend.challenge!.begin(ref.read(todayProvider)),
  );

  /// Says no to a challenge, takes it back, or ends it for both.
  Future<void> dropChallenge(Friend friend) =>
      _remote.setChallenge(friend.pair, null);

  // Syncing

  /// Fetches everything again. Runs on opening the app and the Friends page.
  Future<void> refresh() async {
    if (!ref.mounted || !state.active) return;
    _wantTotals = true;
    _listening ??= _remote
        .friends(state.me!)
        .listen(
          _onFriends,
          onError: (Object error) {
            debugPrint('Friends stopped arriving: $error');
            _listening = null; // The next refresh starts again.
            if (ref.mounted) state = state.copyWith(offline: true);
          },
        );
    await sync();
  }

  /// Makes [totals] what friends see, if anyone can.
  void publish(Totals totals) {
    _toPublish = totals;
    if (state.active) _syncSoon();
  }

  Future<void> _onFriends(List<Friend> friends) async {
    if (!ref.mounted) return;
    final before = {
      for (final friend in state.friends)
        if (friend.accepted) friend.pair,
    };
    final now = {
      for (final friend in friends)
        if (friend.accepted) friend.pair,
    };
    final gone = before.difference(now);
    final ended = [
      for (final habit in state.mine)
        if (gone.contains(habit.pair)) habit,
    ];
    if (now.difference(before).isNotEmpty) _wantTotals = true;
    state = state.copyWith(
      offline: false,
      friends: [...friends]
        ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase())),
      shared: {
        for (final habit in state.shared.values)
          if (!gone.contains(habit.pair)) habit.id: habit,
      },
      totals: {
        for (final friend in friends)
          if (friend.accepted) friend.id: ?state.totals[friend.id],
      },
    );
    _waiting.removeWhere(
      (change, _) => !state.shared.containsKey(change.split('/').first),
    );
    // Before saving, so closing the app in between can't lose them.
    await _keep(ended);
    if (!ref.mounted) return;
    await _save();
    await sync();
  }

  /// Turns shared habits that ended into my own, with their history.
  Future<void> _keep(List<SharedHabit> ended) async {
    final habits = ref.read(habitsProvider.notifier);
    for (final habit in ended) {
      await habits.adopt(
        Habit(
          id: habit.id,
          name: habit.name,
          icon: habit.icon,
          created: habit.joined[state.me]!,
        ),
        habit.daysFor(state.me!),
      );
    }
  }

  void _syncSoon() {
    if (!state.active) return;
    _soon?.cancel();
    _soon = Timer(const Duration(seconds: 1), sync);
  }

  /// Sends nothing while [action] deletes the account, so nothing is left
  /// behind in it. Starts again if that fails.
  Future<void> hold(Future<void> Function() action) async {
    _held = true;
    _soon?.cancel();
    await _running;
    try {
      await action();
    } catch (_) {
      _held = false;
      if (ref.mounted) unawaited(sync());
      rethrow;
    }
  }

  Future<void> sync() {
    _soon?.cancel();
    if (_held) return Future.value();
    if (_running case final running?) {
      _again = true;
      return running;
    }
    return _running = _run().whenComplete(() => _running = null);
  }

  Future<void> _run() async {
    do {
      _again = false;
      if (!ref.mounted || !state.active || _held) return;
      final me = state.me!;
      // Signing out half way must not mix two people.
      bool stillSame() => ref.mounted && state.active && state.me == me;
      try {
        await _exchange(_remote, me, stillSame);
        if (stillSame()) {
          state = state.copyWith(loaded: true, offline: false);
        }
      } catch (error) {
        debugPrint('Friends could not be synced: $error');
        if (!ref.mounted) return;
        if (stillSame()) state = state.copyWith(offline: true);
        if (!_again) return;
      }
    } while (_again);
  }

  Future<void> _exchange(
    FriendsRemote remote,
    String me,
    bool Function() stillSame,
  ) async {
    if (state.profile == null) {
      final profile = await remote.profile(me);
      if (!stillSame()) return;
      if (profile != null && state.profile == null) {
        state = state.copyWith(profile: profile);
        await _save();
      }
    }
    for (final friend in state.accepted.toList()) {
      final waiting = _waitingFor(friend.pair);
      if (_fetched[friend.pair] == friend.touched && waiting.isEmpty) continue;
      if (friend.touched.isEmpty) continue; // Not heard from since opening.
      final rows = await remote.shared(friend.pair);
      if (!stillSame()) return;
      await _merge(rows);
      if (!stillSame()) return;
      _fetched[friend.pair] = friend.touched;
      final sending = _waitingFor(friend.pair);
      if (sending.isEmpty) continue;
      final days = <String, Set<Day>>{};
      for (final change in sending.keys) {
        final [id, day] = change.split('/');
        (days[id] ??= {}).addAll([?Day.tryParse(day)]);
      }
      await remote.share(friend.pair, [
        for (final MapEntry(key: id, value: days) in days.entries)
          (state.shared[id]!, days),
      ]);
      if (!stillSame()) return;
      sending.forEach((change, time) {
        if (_waiting[change] == time) _waiting.remove(change);
      });
      await _save();
    }
    final accepted = state.accepted.toList();
    if (_wantTotals) {
      _wantTotals = false;
      final totals = await Future.wait([
        for (final friend in accepted) remote.totals(friend.id),
      ]);
      if (!stillSame()) return;
      state = state.copyWith(
        totals: {
          ...state.totals,
          for (final (i, friend) in accepted.indexed) friend.id: ?totals[i],
        },
      );
      await _save();
    }
    if (_toPublish case final totals? when accepted.isNotEmpty) {
      final text = jsonEncode(totals.toJson());
      if (text != _published && state.profile != null) {
        await remote.publish(me, totals);
        if (stillSame()) _published = text;
      }
    }
  }

  Map<String, String> _waitingFor(String pair) => {
    for (final MapEntry(key: change, value: time) in _waiting.entries)
      if (state.shared[change.split('/').first]?.pair == pair) change: time,
  };

  Future<void> _merge(List<SharedHabit> rows) async {
    final shared = {...state.shared};
    final ended = <SharedHabit>[];
    final active = {for (final habit in state.mine) habit.id};
    for (final row in rows) {
      final habit = shared[row.id] = shared[row.id]?.merge(row) ?? row;
      if (habit.leftBy.isNotEmpty &&
          habit.leftBy != state.me &&
          active.contains(habit.id)) {
        ended.add(habit);
      }
    }
    state = state.copyWith(shared: shared);
    await _keep(ended);
    if (ref.mounted) await _save();
  }
}
