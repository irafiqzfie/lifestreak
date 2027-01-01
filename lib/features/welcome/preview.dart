import 'dart:async';
import 'dart:math';
import 'dart:ui' show Rect;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/day.dart';
import '../export/exporter.dart';
import '../friends/friend.dart';
import '../friends/friend_challenge.dart';
import '../friends/friends_remote.dart';
import '../habits/habits_controller.dart';
import '../pro/shop.dart';
import '../reminders/reminder_service.dart';

/// Set for the browser preview, which offers made-up habits to look around.
const isPreview = bool.fromEnvironment('PREVIEW');

/// Lets the preview show buying Pro, without a store or money.
class PretendShop implements Shop {
  bool _owned = false;

  @override
  Stream<void> get changes => const Stream.empty();
  @override
  Future<String?> price() async => r'US$14.99';
  @override
  Future<bool> owned() async => _owned;
  @override
  Future<BuyResult> buy() async {
    _owned = true;
    return BuyResult.bought;
  }

  @override
  Future<bool> restore() async => _owned;
  @override
  bool get canManage => false;
  @override
  Future<void> manage() async {}
}

/// Lets the preview show the reminder settings. Nothing is ever sent.
class PretendReminders implements ReminderService {
  @override
  Future<bool> allow() async => true;
  @override
  Future<void> schedule(List<Reminder> reminders) async {}
}

/// The preview runs inside another page, which can't save files.
class PretendExporter implements Exporter {
  @override
  Future<String?> give(String name, String text, Rect from) async =>
      'The app hands you a spreadsheet here. This preview can’t save files.';
}

/// In the preview, friends arrive with the sample habits.
String? pretendAccount(Ref ref) =>
    ref.watch(
      habitsProvider.select(
        (state) => state.habits.any((habit) => habit.id.startsWith('sample_')),
      ),
    )
    ? 'you'
    : null;

/// Made-up friends, so the preview can show comparing and sharing.
class PretendFriends implements FriendsRemote {
  PretendFriends(this._today) {
    final random = Random(4);
    for (final (id, name, chance, streak, title) in const [
      ('haziq', 'Haziq', .72, 19, 'Athlete'),
      ('mei', 'Mei Lin', .6, 8, ''),
      ('nadia', 'Nadia', .66, 34, 'Steady One'),
    ]) {
      final done = [
        for (var ago = _days - 1; ago >= 0; ago--)
          [for (var i = 0; i < 6; i++) random.nextDouble()]
              .where((n) => n < chance)
              .length
              .clamp(ago < streak ? 1 : 0, 6),
      ];
      _totals[id] = Totals(
        name: name,
        from: _today - (_days - 1),
        done: done,
        total: List.filled(_days, 6),
        streak: streak,
        best: streak + 12,
        lastActive: _today,
        title: title,
      );
      _friends[Friend.pairOf('you', id)] = Friend(
        id: id,
        pair: Friend.pairOf('you', id),
        name: name,
        accepted: true,
        askedByMe: true,
        touched: '1',
        challenge: switch (id) {
          'haziq' => FriendChallenge(
            contest: Contest.done,
            length: 14,
            by: 'you',
            start: _today - 5,
          ),
          'mei' => const FriendChallenge(
            contest: Contest.together,
            length: 7,
            target: 60,
            by: 'mei',
          ),
          _ => null,
        },
      );
    }
    Map<Day, Map<String, Tick>> ticks(int days, {required bool today}) => {
      for (var ago = today ? 0 : 1; ago < days; ago++)
        _today - ago: {
          if (ago == 0 || random.nextDouble() < .7)
            'nadia': (done: true, at: '1'),
          if (ago > 0 && random.nextDouble() < .8) 'you': (done: true, at: '1'),
        },
    };
    final pair = Friend.pairOf('you', 'nadia');
    for (final (id, name, icon, joined, today) in const [
      ('shared_1', 'Stretch before bed', 'moon', true, false),
      ('shared_2', 'Tidy for 10 minutes', 'star', true, true),
      ('shared_3', 'Sunday call', 'heart', false, false),
    ]) {
      _shared[id] = SharedHabit(
        id: id,
        pair: pair,
        name: name,
        icon: icon,
        madeBy: 'nadia',
        joined: {'nadia': _today - 27, if (joined) 'you': _today - 27},
        changedAt: '1',
        // One where each ticks their own.
        switched: [if (id == 'shared_2') _today - 27],
        ticks: joined ? ticks(27, today: today) : const {},
      );
    }
  }

  static const _days = 400;
  final Day _today;
  final _totals = <String, Totals>{};
  final _friends = <String, Friend>{};
  final _shared = <String, SharedHabit>{};
  final _changes = StreamController<void>.broadcast();
  Profile _me = (name: 'You', code: 'PREV2345');

  void _tell(String pair, Friend Function(Friend) change) {
    if (_friends[pair] case final friend?) _friends[pair] = change(friend);
    _changes.add(null);
  }

  @override
  Stream<List<Friend>> friends(String me) async* {
    yield _friends.values.toList();
    yield* _changes.stream.map((_) => _friends.values.toList());
  }

  @override
  Future<Profile?> profile(String me) async => _me;
  @override
  Future<void> saveProfile(
    String me,
    Profile profile, {
    String? oldCode,
  }) async => _me = profile;
  @override
  Future<Asked> ask(String me, Profile profile, String code) async =>
      code == _me.code ? Asked.yourself : Asked.unknownCode;
  @override
  Future<void> accept(String pair) async {}
  @override
  Future<void> remove(String pair) async {
    _friends.remove(pair);
    _shared.removeWhere((_, habit) => habit.pair == pair);
    _changes.add(null);
  }

  @override
  Future<List<SharedHabit>> shared(String pair) async => [
    for (final habit in _shared.values)
      if (habit.pair == pair) habit,
  ];
  @override
  Future<void> share(String pair, List<(SharedHabit, Set<Day>)> changes) async {
    for (final (habit, _) in changes) {
      _shared[habit.id] = habit;
    }
  }

  Friend _with(Friend f, {Snooze? snooze, FriendChallenge? challenge}) =>
      Friend(
        id: f.id,
        pair: f.pair,
        name: f.name,
        accepted: true,
        askedByMe: true,
        touched: f.touched,
        snoozeTo: snooze,
        challenge: challenge,
      );

  @override
  Future<void> snooze(String me, String pair, Snooze snooze) async =>
      _tell(pair, (f) => _with(f, snooze: snooze, challenge: f.challenge));

  /// Made-up friends say yes right away.
  @override
  Future<void> setChallenge(String pair, FriendChallenge? challenge) async =>
      _tell(
        pair,
        (f) => _with(
          f,
          snooze: f.snoozeTo,
          challenge: challenge?.start == null
              ? challenge?.begin(_today)
              : challenge,
        ),
      );
  @override
  Future<Totals?> totals(String person) async => _totals[person];
  @override
  Future<void> publish(String me, Totals totals) async {}
}
