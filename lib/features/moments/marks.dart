import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/day.dart';
import '../../core/plan.dart';
import '../../core/store.dart';
import '../challenges/challenge.dart';
import '../sync/journal.dart';
import '../sync/sync_remote.dart' show Mark;

/// A stretch of days with an end, over all habits together.
@immutable
class Round {
  const Round(this.start, this.length);
  final Day start;
  final int length;

  static const lengths = [7, 14, 30];

  Day get last => start + (length - 1);
  bool isOver(Day today) => today > last;

  /// 1 on the first day.
  int dayNumber(Day today) =>
      (today.number - start.number + 1).clamp(1, length);

  String get _text => '${start.key}/$length';
  static Round? _parse(String? text) {
    final parts = (text ?? '').split('/');
    final start = Day.tryParse(parts.first);
    final length = int.tryParse(parts.last);
    return start == null || !lengths.contains(length)
        ? null
        : Round(start, length!);
  }
}

/// Everything someone keeps besides habits and ticks, as short named texts.
@immutable
class Marks {
  Marks([this._all = const {}]);
  final Map<String, String> _all;

  static const _day = 'day:', _round = 'round';
  static const _review = 'review', _ended = 'streak_end';
  static const _challenge = 'challenge', _won = 'won:';
  static const _title = 'title', _seenTitle = 'title:';
  static const _plan = 'plan:', _order = 'order';

  /// The days marked as meaningful.
  late final Set<Day> meaningful = {
    for (final key in _all.keys)
      if (key.startsWith(_day)) ?Day.tryParse(key.substring(_day.length)),
  };

  /// The days each habit counts on, by habit id. Those that always count are
  /// left out.
  late final Map<String, HabitPlan> plans = {
    for (final MapEntry(:key, :value) in _all.entries)
      if (key.startsWith(_plan))
        key.substring(_plan.length): HabitPlan.parse(value),
  };

  /// Habit ids in the order someone put them in. May hold some that are gone,
  /// and newer habits aren't in it.
  late final List<String> order = switch (_all[_order]) {
    null => const [],
    final text => text.split(','),
  };

  /// The round going on, or the last one until it is put away.
  late final Round? round = Round._parse(_all[_round]);

  /// The challenge going on, or the last one until it is put away.
  late final Challenge? challenge = Challenge.parse(_all[_challenge]);

  /// How many challenges were reached and put away.
  late final int challengesWon = _all.keys
      .where((key) => key.startsWith(_won))
      .length;

  /// The name of the title someone goes by.
  String? get title => _all[_title];

  /// The names of the titles they know they've earned.
  late final Set<String> seenTitles = {
    for (final key in _all.keys)
      if (key.startsWith(_seenTitle)) key.substring(_seenTitle.length),
  };

  /// The first day of the last week that was looked back on.
  late final Day? reviewed = Day.tryParse(_all[_review] ?? '');

  /// The last day of the last streak that was closed.
  late final Day? closedStreak = Day.tryParse(_all[_ended] ?? '');
}

/// Saves marks on the device, and notes each change for the account.
class MarksController extends Notifier<Marks> {
  static const _key = 'marks';

  Store get _store => ref.read(storeProvider);
  SyncJournal get _journal => ref.read(journalProvider);

  @override
  Marks build() {
    final saved = ref.watch(storeProvider).read(_key);
    if (saved is! String) return Marks();
    try {
      return Marks((jsonDecode(saved) as Map).cast<String, String>());
    } catch (error) {
      debugPrint('The marks could not be read: $error');
      return Marks();
    }
  }

  Future<void> _save(Map<String, String> all) {
    state = Marks(all);
    return _store.write(_key, jsonEncode(all));
  }

  Future<void> _set(String key, String? value) => _setAll({key: value});

  /// Sets marks, and removes those without a value.
  Future<void> _setAll(Map<String, String?> marks) async {
    if (marks.isEmpty) return;
    final all = {...state._all};
    marks.forEach((key, value) {
      value == null ? all.remove(key) : all[key] = value;
    });
    final saved = _save(all);
    await _journal.record(marks.keys.map(SyncJournal.mark).toList());
    await saved;
  }

  Future<void> toggleMeaningful(Day day) => _set(
    '${Marks._day}${day.key}',
    state.meaningful.contains(day) ? null : 'yes',
  );

  /// Sets on which days a habit counts.
  Future<void> setPlan(String habit, HabitPlan plan) async {
    final key = '${Marks._plan}$habit';
    final text = plan == HabitPlan.everyDay ? null : plan.text;
    if (state._all[key] != text) await _set(key, text);
  }

  Future<void> setOrder(Iterable<String> habits) =>
      _set(Marks._order, habits.join(','));

  /// Hands the days and the place of a habit to the one that replaces it.
  Future<void> replaceHabit(String old, String habit) => _setAll({
    if (state._all['${Marks._plan}$old'] case final plan?)
      '${Marks._plan}$habit': plan,
    if (state.order.contains(old))
      Marks._order: [for (final id in state.order) id == old ? habit : id]
          .join(','),
  });

  /// Drops what was kept for a habit that is gone.
  Future<void> forgetHabit(String habit) => setPlan(habit, HabitPlan.everyDay);

  Future<void> startRound(Day today, int length) =>
      _set(Marks._round, Round(today, length)._text);
  Future<void> endRound() => _set(Marks._round, null);
  Future<void> startChallenge(Challenge challenge) =>
      _set(Marks._challenge, challenge.text);

  /// Puts the challenge away. It's kept on the list when it was [won].
  Future<void> endChallenge({bool won = false}) {
    final challenge = state.challenge;
    return _setAll({
      Marks._challenge: null,
      if (won && challenge != null)
        '${Marks._won}${challenge.start.key}:${state.challengesWon}':
            challenge.text,
    });
  }

  Future<void> setTitle(String? name) => _set(Marks._title, name);
  Future<void> setSeenTitles(Iterable<String> names) =>
      _setAll({for (final name in names) '${Marks._seenTitle}$name': 'yes'});
  Future<void> setReviewed(Day week) => _set(Marks._review, week.key);
  Future<void> closeStreak(Day last) => _set(Marks._ended, last.key);

  /// Removes everything, here and in the account if there is one.
  Future<void> deleteAll() async {
    await _journal.record(everyChange().toList());
    await clear();
  }

  /// Empties this device only.
  Future<void> clear() {
    state = Marks();
    return _store.remove(_key);
  }

  // Syncing

  Iterable<String> everyChange() => state._all.keys.map(SyncJournal.mark);

  /// The marks that carry [changes]. An empty value means it was removed.
  Map<String, Mark> marksFor(Map<String, String> changes) => {
    for (final MapEntry(key: change, value: at) in changes.entries)
      if (SyncJournal.markOf(change) case final key?)
        key: (value: state._all[key] ?? '', at: at),
  };

  /// Takes in marks from the account, except where this device has a newer
  /// change still waiting to be sent.
  Future<void> applyRemote(
    Map<String, Mark> marks,
    bool Function(String change) isWaiting,
  ) async {
    final all = {...state._all};
    marks.forEach((key, mark) {
      if (isWaiting(SyncJournal.mark(key))) return;
      mark.value.isEmpty ? all.remove(key) : all[key] = mark.value;
    });
    if (!mapEquals(all, state._all)) await _save(all);
  }
}

final marksProvider = NotifierProvider<MarksController, Marks>(
  MarksController.new,
);
