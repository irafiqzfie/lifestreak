import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/clock.dart';
import '../../core/day.dart';
import '../../core/progress.dart';
import '../../core/store.dart';
import 'earlier_icons.dart';
import 'habit.dart';

@immutable
class HabitsState {
  const HabitsState({this.habits = const [], this.logs = const {}});

  final List<Habit> habits;

  /// For each habit id, the days it was done.
  final Map<String, Set<Day>> logs;

  bool isDone(String id, Day day) => logs[id]?.contains(day) ?? false;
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
  Future<void> toggle(String id, Day day) {
    final days = {...?state.logs[id]};
    final done = days.add(day);
    if (!done) days.remove(day);
    state = HabitsState(habits: state.habits, logs: {...state.logs, id: days});
    final key = logKey(id, day);
    return done ? _store.write(key, true) : _store.remove(key);
  }

  Future<void> add({required String name, required String icon}) {
    final habit = Habit(
      id: 'h_${ref.read(nowProvider)().microsecondsSinceEpoch}',
      name: name.trim(),
      icon: icon,
      created: ref.read(todayProvider),
    );
    state = HabitsState(habits: [...state.habits, habit], logs: state.logs);
    return _saveList();
  }

  Future<void> edit(String id, {required String name, required String icon}) {
    state = HabitsState(
      habits: [
        for (final habit in state.habits)
          habit.id == id
              ? habit.copyWith(name: name.trim(), icon: icon)
              : habit,
      ],
      logs: state.logs,
    );
    return _saveList();
  }

  /// Removes the habit and its history.
  Future<void> delete(String id) async {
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

  Future<void> clear() async {
    state = const HabitsState();
    for (final key in _store.keys.toList()) {
      if (key == listKey || _logKey.hasMatch(key)) await _store.remove(key);
    }
  }
}

final habitsProvider = NotifierProvider<HabitsController, HabitsState>(
  HabitsController.new,
);

final progressProvider = Provider<Progress>((ref) {
  final state = ref.watch(habitsProvider);
  return Progress(
    today: ref.watch(todayProvider),
    logs: state.logs,
    created: {for (final habit in state.habits) habit.id: habit.created},
  );
});
