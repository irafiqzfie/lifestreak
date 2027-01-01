import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/day.dart';
import 'friend.dart';
import 'friend_challenge.dart';

enum Asked { sent, waiting, nowFriends, friendsAlready, unknownCode, yourself }

/// Where friends and shared habits are kept.
abstract class FriendsRemote {
  /// Friends and requests, now and after every change.
  Stream<List<Friend>> friends(String me);

  Future<Profile?> profile(String me);

  /// Saves the name and code. [oldCode] stops working.
  Future<void> saveProfile(String me, Profile profile, {String? oldCode});

  /// Asks whoever has [code] to be friends.
  Future<Asked> ask(String me, Profile profile, String code);
  Future<void> accept(String pair);

  /// Ends a friendship or a request, with everything kept for it.
  Future<void> remove(String pair);

  Future<List<SharedHabit>> shared(String pair);

  /// Saves shared habits, with only the ticks of the days named for each.
  Future<void> share(String pair, List<(SharedHabit, Set<Day>)> changes);
  Future<void> snooze(String me, String pair, Snooze snooze);

  /// Replaces the challenge of a pair, or removes it.
  Future<void> setChallenge(String pair, FriendChallenge? challenge);

  Future<Totals?> totals(String person);
  Future<void> publish(String me, Totals totals);
}

/// Keeps friends in Cloud Firestore, within its free plan:
///
/// - `users/<account>/friends/profile`: my name and code
/// - `codes/<code>`: whose code it is
/// - `people/<account>`: the totals friends can see
/// - `pairs/<a>_<b>`: a friendship or request, with the challenge between the
///   two, and `habits` and `years` below it for what they share
///
/// The app listens to its pairs only. Every shared change also marks the pair,
/// so the other phone hears of it and fetches the rest.
class FirebaseFriendsRemote implements FriendsRemote {
  const FirebaseFriendsRemote(this._db);
  final FirebaseFirestore _db;

  static const _patience = Duration(seconds: 30);
  static const _fromServer = GetOptions(source: Source.server);

  DocumentReference<Map<String, dynamic>> _profile(String me) =>
      _db.doc('users/$me/friends/profile');
  DocumentReference<Map<String, dynamic>> _code(String code) =>
      _db.doc('codes/$code');
  DocumentReference<Map<String, dynamic>> _person(String person) =>
      _db.doc('people/$person');
  DocumentReference<Map<String, dynamic>> _pair(String pair) =>
      _db.doc('pairs/$pair');
  Query<Map<String, dynamic>> _pairs(String me) =>
      _db.collection('pairs').where('people', arrayContains: me);

  static String _name(String habit) => Uri.encodeComponent(habit);

  @override
  Stream<List<Friend>> friends(String me) =>
      _pairs(me)
          .snapshots(includeMetadataChanges: true)
          // Without a connection the list looks empty, which it may not be.
          .where((s) => !s.metadata.isFromCache && !s.metadata.hasPendingWrites)
          .map((s) => [for (final doc in s.docs) ?_friend(me, doc)]);

  static Friend? _friend(
    String me,
    QueryDocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final data = doc.data();
    if (data case {
      'people': List people,
      'names': Map names,
      'asked_by': String askedBy,
      'state': String state,
      'snoozes': Map snoozes,
      'touched_at': Timestamp touched,
    }) {
      final other = people.firstWhere((id) => id != me, orElse: () => null);
      if (other is! String) return null;
      Snooze? snooze(String from) => switch (snoozes[from]) {
        {'habit': String habit, 'day': String day} => (habit: habit, day: day),
        _ => null,
      };
      return Friend(
        id: other,
        pair: doc.id,
        name: '${names[other]}',
        accepted: state == 'friends',
        askedByMe: askedBy == me,
        touched: '${touched.seconds}.${touched.nanoseconds}',
        snoozeFrom: snooze(other),
        snoozeTo: snooze(me),
        challenge: FriendChallenge.fromJson(data['challenge']),
      );
    }
    return null;
  }

  @override
  Future<Profile?> profile(String me) async {
    final saved = await _profile(me).get(_fromServer).timeout(_patience);
    return switch (saved.data()) {
      {'name': String name, 'code': String code} => (name: name, code: code),
      _ => null,
    };
  }

  @override
  Future<void> saveProfile(String me, Profile profile, {String? oldCode}) {
    final batch = _db.batch()
      ..set(_code(profile.code), {'owner': me, 'name': profile.name})
      ..set(_profile(me), {'name': profile.name, 'code': profile.code});
    if (oldCode != null && oldCode != profile.code) {
      batch.delete(_code(oldCode));
    }
    return batch.commit().timeout(_patience);
  }

  @override
  Future<Asked> ask(String me, Profile profile, String code) async {
    final found = await _code(code).get(_fromServer).timeout(_patience);
    final other = found.data()?['owner'];
    if (other is! String) return Asked.unknownCode;
    if (other == me) return Asked.yourself;
    final pair = _pair(Friend.pairOf(me, other));
    final now = (await pair.get(_fromServer).timeout(_patience)).data();
    if (now != null) {
      if (now['state'] == 'friends') return Asked.friendsAlready;
      if (now['asked_by'] == me) return Asked.waiting;
      await accept(pair.id);
      return Asked.nowFriends;
    }
    await pair
        .set({
          'people': [me, other]..sort(),
          'names': {me: profile.name, other: found.data()!['name']},
          'asked_by': me,
          'code': code,
          'state': 'asked',
          'snoozes': <String, Object>{},
          'touched_at': FieldValue.serverTimestamp(),
        })
        .timeout(_patience);
    return Asked.sent;
  }

  @override
  Future<void> accept(String pair) => _pair(pair)
      .update({'state': 'friends', 'touched_at': FieldValue.serverTimestamp()})
      .timeout(_patience);

  @override
  Future<void> remove(String pair) async {
    // The pair goes last: without it nobody could reach the rest.
    for (final part in const ['years', 'habits']) {
      await _erase(_pair(pair).collection(part));
    }
    await _pair(pair).delete().timeout(_patience);
    // A tick from the other phone may have arrived in between.
    for (final part in const ['years', 'habits']) {
      await _erase(_pair(pair).collection(part));
    }
  }

  @override
  Future<List<SharedHabit>> shared(String pair) async {
    final [habits, years] = await Future.wait([
      for (final part in const ['habits', 'years'])
        _pair(pair).collection(part).get(_fromServer).timeout(_patience),
    ]);
    final allYears = [for (final doc in years.docs) doc.data()];
    return [
      for (final doc in habits.docs)
        ?SharedHabit.fromJson(pair, doc.data(), allYears),
    ];
  }

  @override
  Future<void> share(String pair, List<(SharedHabit, Set<Day>)> changes) async {
    // Firestore takes up to 500 changes at once, and few are ever waiting.
    const most = 50;
    for (var i = 0; i < changes.length; i += most) {
      final batch = _db.batch();
      for (final (habit, days) in changes.skip(i).take(most)) {
        batch.set(
          _pair(pair).collection('habits').doc(_name(habit.id)),
          habit.habitJson(),
          SetOptions(merge: true),
        );
        for (final year in {for (final day in days) day.year}) {
          batch.set(
            _pair(pair).collection('years').doc('${_name(habit.id)}_$year'),
            habit.yearJson(year, only: days),
            SetOptions(merge: true),
          );
        }
      }
      batch.update(_pair(pair), {'touched_at': FieldValue.serverTimestamp()});
      await batch.commit().timeout(_patience);
    }
  }

  @override
  Future<void> snooze(String me, String pair, Snooze snooze) =>
      _pair(pair)
          .update({
            'snoozes.$me': {
              'habit': snooze.habit,
              'day': snooze.day,
              'at': FieldValue.serverTimestamp(),
            },
            'touched_at': FieldValue.serverTimestamp(),
          })
          .timeout(_patience);

  @override
  Future<void> setChallenge(String pair, FriendChallenge? challenge) =>
      _pair(pair)
          .update({
            'challenge': challenge?.toJson() ?? FieldValue.delete(),
            'touched_at': FieldValue.serverTimestamp(),
          })
          .timeout(_patience);

  @override
  Future<Totals?> totals(String person) async {
    final saved = await _person(person).get(_fromServer).timeout(_patience);
    return saved.exists ? Totals.fromJson(saved.data()!) : null;
  }

  @override
  Future<void> publish(String me, Totals totals) =>
      _person(me).set(totals.toJson()).timeout(_patience);

  /// Deletes everything about friends that the account holds.
  Future<void> eraseAll(String me) async {
    final pairs = await _pairs(me).get(_fromServer).timeout(_patience);
    for (final pair in pairs.docs) {
      await remove(pair.id);
    }
    await _person(me).delete().timeout(_patience);
    if (await profile(me) case final profile?) {
      await _code(profile.code).delete().timeout(_patience);
      await _profile(me).delete().timeout(_patience);
    }
  }

  Future<void> _erase(Query<Map<String, dynamic>> query) async {
    const most = 400;
    while (true) {
      final found = await query.limit(most).get(_fromServer).timeout(_patience);
      if (found.docs.isEmpty) return;
      final batch = _db.batch();
      for (final document in found.docs) {
        batch.delete(document.reference);
      }
      await batch.commit().timeout(_patience);
      if (found.docs.length < most) return;
    }
  }
}

/// Replaced in main(). Null when accounts are unavailable.
final friendsRemoteProvider = Provider<FriendsRemote?>((ref) => null);
