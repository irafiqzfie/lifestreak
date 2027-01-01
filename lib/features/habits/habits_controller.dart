import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/clock.dart';
import '../../core/day.dart';
import '../../core/plan.dart';
import '../../core/progress.dart';
import '../../core/store.dart';
import '../friends/friends_controller.dart';
import '../moments/marks.dart';
import '../sync/journal.dart';
import '../sync/sync_remote.dart' show Row;
import 'earlier_icons.dart';
import 'habit.dart';

@immutable
class HabitsState {
  const HabitsState({this.habits = const [], this.logs = const {}});

  final List<Habit> habits;

  /// For each habit id, the days it was done.
  final Map<String, Set<Day>> logs;

  bool isDone(String id, Day day) => logs[id]?.contains(day) ?? false;

  /// Whether [habit] belongs on [day]'s list: it counts then, or it was done
  /// all the same.
  bool isOn(Habit habit, Day day) =>
      habit.plan.counts(day) || isDone(habit.id, day);

  /// The scores and streaks of all habits, or only [some].
  Progress progress(Day today, [Iterable<Habit>? some]) => Progress(
    today: today,
    logs: logs,
    created: {for (final habit in some ?? habits) habit.id: habit.created},
    plans: {for (final habit in some ?? habits) habit.id: habit.plan},
  );
}

/// Keeps habits and their history, saving every change to the device.
///
/// The saved layout is the one the first Lifestreak app used: the list under
/// `habit_list`, and one `habit_log_<id>_<date>` entry for each completed day.
class HabitsController extends Notifier<HabitsState> {
  static const listKey = 'habit_list';
  static final _logKey = RegExp(r'^habit_log_(.+)_(\d{4}-\d{2}-\d{2})$');

  static String logKey(String id, Day day) => 'habit_log_${id}_${day.key}';

  Store get _store => ref.read(storeProvider);
  SyncJournal get _journal => ref.read(journalProvider);

  @override
  HabitsState build() {
    final store = ref.watch(storeProvider);
    final logs = <String, Set<Day>>{};
    for (final key in store.keys) {
      final match = _logKey.firstMatch(key);
      final day = match == null ? null : Day.tryParse(match[2]!);
      if (day != null && store.read(key) == true) {
        logs.putIfAbsent(match![1]!, () => {}).add(day);
      }
    }
    return HabitsState(habits: _readList(store, logs), logs: logs);
  }

  List<Habit> _readList(Store store, Map<String, Set<Day>> logs) {
    final saved = store.read(listKey);
    if (saved is! String) return const [];
    try {
      return [
        for (final item in jsonDecode(saved) as List)
          if (item case {'id': String id, 'name': String name})
            Habit(
              id: id,
              name: name,
              icon: item['icon'] is String
                  ? item['icon'] as String
                  : earlierIcons[item['iconCodePoint']] ?? 'star',
              created:
                  Day.tryParse('${item['created']}') ??
                  _earliest(logs[id]) ??
                  ref.read(todayProvider),
            ),
      ];
    } on FormatException catch (error) {
      debugPrint('The saved habit list could not be read: $error');
      return const [];
    }
  }

  static Day? _earliest(Set<Day>? days) => days == null || days.isEmpty
      ? null
      : days.reduce((a, b) => a < b ? a : b);

  Future<void> _saveList() => _store.write(
    listKey,
    jsonEncode([for (final habit in state.habits) habit.toJson()]),
  );

  /// One tap marks a habit done, a second tap undoes it.
  Future<void> toggle(String id, Day day) async {
    final days = {...?state.logs[id]};
    final done = days.add(day);
    if (!done) days.remove(day);
    state = HabitsState(habits: state.habits, logs: {...state.logs, id: days});
    await _journal.record([SyncJournal.log(id, day)]);
    await _storeLog(id, day, done);
  }

  Future<void> _storeLog(String id, Day day, bool done) {
    final key = logKey(id, day);
    return done ? _store.write(key, true) : _store.remove(key);
  }

  /// Adds a habit that counts on [days], and gives back its id.
  Future<String> add({
    required String name,
    required String icon,
    int days = HabitPlan.all,
  }) async => (await addAll([(name, icon)], days: days)).single;

  /// Adds a habit for each name and icon, and gives back their ids.
  Future<List<String>> addAll(
    List<(String, String)> habits, {
    int days = HabitPlan.all,
  }) async {
    final id = ref.read(nowProvider)().microsecondsSinceEpoch;
    final added = [
      for (final (i, (name, icon)) in habits.indexed)
        Habit(
          id: 'h_${id + i}',
          name: name.trim(),
          icon: icon,
          created: ref.read(todayProvider),
        ),
    ];
    // Without waiting, so the habits never show up without their days.
    final plans = [
      for (final habit in added)
        ref.read(marksProvider.notifier).setPlan(habit.id, HabitPlan.of(days)),
    ];
    state = HabitsState(habits: [...state.habits, ...added], logs: state.logs);
    await _journal.record([
      for (final habit in added) SyncJournal.habit(habit.id),
    ]);
    await _saveList();
    await Future.wait(plans);
    return [for (final habit in added) habit.id];
  }

  Future<void> edit(
    String id, {
    required String name,
    required String icon,
  }) async {
    state = HabitsState(
      habits: [
        for (final habit in state.habits)
          habit.id == id
              ? habit.copyWith(name: name.trim(), icon: icon)
              : habit,
      ],
      logs: state.logs,
    );
    await _journal.record([SyncJournal.habit(id)]);
    await _saveList();
  }

  /// Removes the habit and its history.
  Future<void> delete(String id) async {
    await _journal.record([SyncJournal.habit(id)]);
    await _drop(id);
    await ref.read(marksProvider.notifier).forgetHabit(id);
  }

  /// Takes in a habit that was shared until now, with its history.
  Future<void> adopt(Habit habit, Set<Day> days) async {
    if (state.habits.any((h) => h.id == habit.id)) return;
    state = HabitsState(
      habits: [...state.habits, habit],
      logs: {...state.logs, habit.id: days},
    );
    await _journal.record([
      SyncJournal.habit(habit.id),
      for (final day in days) SyncJournal.log(habit.id, day),
    ]);
    await _saveList();
    for (final day in days) {
      await _storeLog(habit.id, day, true);
    }
  }

  Future<void> _drop(String id) async {
    final days = state.logs[id] ?? const <Day>{};
    state = HabitsState(
      habits: state.habits.where((habit) => habit.id != id).toList(),
      logs: {...state.logs}..remove(id),
    );
    await _saveList();
    for (final day in days) {
      await _store.remove(logKey(id, day));
    }
  }

  Future<void> replaceAll(HabitsState next) async {
    await clear();
    state = next;
    await _saveList();
    for (final MapEntry(key: id, value: days) in next.logs.entries) {
      for (final day in days) {
        await _store.write(logKey(id, day), true);
      }
    }
  }

  /// Deletes every habit and mark, here and in the account if there is one.
  Future<void> deleteAll() async {
    await _journal.record([
      for (final habit in state.habits) SyncJournal.habit(habit.id),
    ]);
    await ref.read(marksProvider.notifier).deleteAll();
    await _clearStored();
  }

  /// Empties this device only, and unlinks it from any account.
  Future<void> clear() async {
    await _journal.forget();
    await ref.read(marksProvider.notifier).clear();
    await _clearStored();
  }

  Future<void> _clearStored() async {
    state = const HabitsState();
    for (final key in _store.keys.toList()) {
      if (key == listKey || _logKey.hasMatch(key)) await _store.remove(key);
    }
  }

  // Syncing

  /// Everything on this device, as changes to send.
  Iterable<String> everyChange() => [
    for (final habit in state.habits) ...[
      SyncJournal.habit(habit.id),
      for (final day in state.logs[habit.id] ?? const <Day>{})
        SyncJournal.log(habit.id, day),
    ],
  ];

  /// The rows that carry [changes], as things stand now.
  ({List<Row> habits, List<Row> logs}) rowsFor(Map<String, String> changes) {
    final byId = {for (final habit in state.habits) habit.id: habit};
    final Day today = ref.read(todayProvider);
    final habits = <Row>[], logs = <Row>[];
    for (final MapEntry(key: change, value: time) in changes.entries) {
      if (change.startsWith('habit:')) {
        final id = change.substring('habit:'.length);
        final habit = byId[id];
        habits.add({
          'id': id,
          'name': habit?.name ?? '',
          'icon': habit?.icon ?? 'star',
          'created': (habit?.created ?? today).key,
          'deleted': habit == null,
          'changed_at': time,
        });
      } else {
        final date = change.substring(4, 14), id = change.substring(15);
        // A deleted habit takes its history with it.
        if (!byId.containsKey(id)) continue;
        logs.add({
          'habit_id': id,
          'date': date,
          'completed': state.isDone(id, Day.tryParse(date)!),
          'changed_at': time,
        });
      }
    }
    return (habits: habits, logs: logs);
  }

  /// Takes in rows from the account, except where this device has a newer
  /// change still waiting to be sent.
  Future<void> applyRemote(
    List<Row> habitRows,
    List<Row> logRows,
    bool Function(String change) isWaiting,
  ) async {
    final here = {for (final habit in state.habits) habit.id};
    for (final row in habitRows) {
      if (row['deleted'] == true && here.contains(row['id'])) {
        await _drop(row['id'] as String);
      }
    }
    // No waiting from here until the state is set, so no tap can slip between.
    final habits = {for (final habit in state.habits) habit.id: habit};
    final logs = {...state.logs};
    for (final row in habitRows) {
      final id = row['id'] as String;
      if (row['deleted'] == true || isWaiting(SyncJournal.habit(id))) continue;
      habits[id] = Habit(
        id: id,
        name: row['name'] as String,
        icon: row['icon'] as String,
        created: Day.tryParse(row['created'] as String)!,
      );
    }
    final changed = <(String, Day)>[];
    for (final row in logRows) {
      final id = row['habit_id'] as String;
      final day = Day.tryParse(row['date'] as String)!;
      final done = row['completed'] as bool;
      if (!habits.containsKey(id) || isWaiting(SyncJournal.log(id, day))) {
        continue;
      }
      if ((logs[id]?.contains(day) ?? false) == done) continue;
      logs[id] = {...?logs[id]};
      done ? logs[id]!.add(day) : logs[id]!.remove(day);
      changed.add((id, day));
    }
    state = HabitsState(habits: habits.values.toList(), logs: logs);
    await _saveList();
    for (final (id, day) in changed) {
      await _storeLog(id, day, state.isDone(id, day));
    }
  }
}

final habitsProvider = NotifierProvider<HabitsController, HabitsState>(
  HabitsController.new,
);

/// My own habits and the ones I share with friends, in the order I put them
/// in. New ones come last. Includes paused ones.
final allHabitsProvider = Provider<HabitsState>((ref) {
  final own = ref.watch(habitsProvider);
  final friends = ref.watch(friendsProvider);
  final marks = ref.watch(marksProvider);
  final shared = friends.mine.toList();
  final habits = [
    for (final habit in own.habits) habit.copyWith(plan: marks.plans[habit.id]),
    for (final habit in shared)
      Habit(
        id: habit.id,
        name: habit.name,
        icon: habit.icon,
        created: habit.joined[friends.me]!,
        partner: friends.nameOf(friends.friendOf(habit)!),
        plan: marks.plans[habit.id] ?? HabitPlan.everyDay,
      ),
  ];
  if (marks.order.isNotEmpty) {
    final places = {for (final (i, id) in marks.order.indexed) id: i};
    // Sorting alone could mix up habits without a place.
    final before = {for (final (i, habit) in habits.indexed) habit.id: i};
    int place(Habit habit) =>
        places[habit.id] ?? places.length + before[habit.id]!;
    habits.sort((a, b) => place(a).compareTo(place(b)));
  }
  return HabitsState(
    habits: habits,
    logs: {
      ...own.logs,
      for (final habit in shared) habit.id: habit.daysFor(friends.me!),
    },
  );
});

final progressProvider = Provider<Progress>(
  (ref) => ref.watch(allHabitsProvider).progress(ref.watch(todayProvider)),
);
