import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart' show TimeOfDay;

import '../../core/clock.dart';
import '../../core/store.dart';
import '../habits/habits_controller.dart';
import 'reminder_service.dart';

/// The times of the daily reminders, earliest first.
class RemindersController extends Notifier<List<TimeOfDay>> {
  static const _key = 'reminder_times';

  /// The most daily reminders, and the most together with those of habits.
  static const most = 6, mostInAll = 12;

  /// iPhones keep at most 64 waiting messages. With [mostInAll] a day, that
  /// is enough for five days without opening the app.
  static const waiting = 60;

  @override
  List<TimeOfDay> build() {
    final saved = ref.watch(storeProvider).read(_key);
    return [
      for (final m in RegExp(
        r'\b([01]\d|2[0-3]):([0-5]\d)\b',
      ).allMatches(saved is String ? saved : ''))
        TimeOfDay(hour: int.parse(m[1]!), minute: int.parse(m[2]!)),
    ];
  }

  Future<void> _set(Iterable<TimeOfDay> times) {
    state = {...times}.toList()..sort((a, b) => a.compareTo(b));
    final store = ref.read(storeProvider);
    String two(int n) => n.toString().padLeft(2, '0');
    return state.isEmpty
        ? store.remove(_key)
        : store.write(
            _key,
            [for (final t in state) '${two(t.hour)}:${two(t.minute)}']
                .join(','),
          );
  }

  /// False when the phone doesn't allow reminders.
  Future<bool> add(TimeOfDay time) async {
    if (!await ref.read(reminderServiceProvider)!.allow()) return false;
    await _set([...state, time]);
    return true;
  }

  Future<void> move(TimeOfDay from, TimeOfDay to) =>
      _set([for (final time in state) time == from ? to : time]);

  Future<void> remove(TimeOfDay time) => _set(state.where((t) => t != time));
}

final remindersProvider =
    NotifierProvider<RemindersController, List<TimeOfDay>>(
      RemindersController.new,
    );

/// The time of day each habit has its own reminder at, by habit id. Kept on
/// this device only, like the daily ones, so two devices don't both ring.
class HabitRemindersController extends Notifier<Map<String, TimeOfDay>> {
  static const _key = 'habit_reminders';

  @override
  Map<String, TimeOfDay> build() {
    final saved = ref.watch(storeProvider).read(_key);
    if (saved is! String) return const {};
    try {
      return {
        for (final MapEntry(:key, :value) in (jsonDecode(saved) as Map).entries)
          if (value case final int minutes)
            '$key': TimeOfDay(hour: minutes ~/ 60 % 24, minute: minutes % 60),
      };
    } catch (error) {
      debugPrint('The habit reminders could not be read: $error');
      return const {};
    }
  }

  /// Moves the reminder of [habit] to [time], or removes it. Also tidies up
  /// after habits that are gone.
  Future<void> set(String habit, TimeOfDay? time) {
    if (state[habit] == time) return Future.value();
    final here = {for (final h in ref.read(allHabitsProvider).habits) h.id};
    state = {
      for (final MapEntry(:key, :value) in state.entries)
        if (key != habit && here.contains(key)) key: value,
      habit: ?time,
    };
    final store = ref.read(storeProvider);
    return state.isEmpty
        ? store.remove(_key)
        : store.write(
            _key,
            jsonEncode({
              for (final MapEntry(:key, :value) in state.entries)
                key: value.hour * 60 + value.minute,
            }),
          );
  }
}

final habitRemindersProvider =
    NotifierProvider<HabitRemindersController, Map<String, TimeOfDay>>(
      HabitRemindersController.new,
    );

/// How many reminders a day there are, daily ones and those of habits.
final reminderCountProvider = Provider<int>((ref) {
  final own = ref.watch(habitRemindersProvider);
  return ref.watch(remindersProvider).length +
      ref
          .watch(allHabitsProvider)
          .habits
          .where((habit) => own.containsKey(habit.id))
          .length;
});

/// What to remind of over the coming days, earliest first. Quiet about what
/// is done already, and on rest days.
final reminderTimesProvider = Provider<List<Reminder>>((ref) {
  final times = ref.watch(remindersProvider);
  final own = ref.watch(habitRemindersProvider);
  final today = ref.watch(todayProvider);
  final state = ref.watch(allHabitsProvider);
  if (times.isEmpty && own.isEmpty) return const [];
  final now = ref.read(nowProvider)();
  final all = <Reminder>[];
  for (var day = today; day < today + 30; day += 1) {
    final open = [
      for (final habit in state.habits)
        if (habit.plan.counts(day) && !state.isDone(habit.id, day)) habit,
    ];
    if (open.isEmpty) continue;
    DateTime at(TimeOfDay time) =>
        DateTime(day.year, day.month, day.dayOfMonth, time.hour, time.minute);
    final some = <Reminder>[
      for (final time in times) (at: at(time), habit: null, name: null),
      for (final habit in open)
        if (own[habit.id] case final time?)
          (at: at(time), habit: habit.id, name: habit.name),
    ]..sort((a, b) => a.at.compareTo(b.at));
    final ahead = some.where((reminder) => reminder.at.isAfter(now));
    // Only whole days, so the last one isn't reminded of by half.
    if (all.length + ahead.length > RemindersController.waiting) break;
    all.addAll(ahead);
  }
  return all;
});

/// Hands the times to the phone whenever they change.
final reminderSchedulerProvider = Provider<void>((ref) {
  final service = ref.watch(reminderServiceProvider);
  if (service == null) return;
  var last = Future<void>.value();
  ref.listen(reminderTimesProvider, (before, times) {
    // Most ticks don't change any reminder.
    if (listEquals(before, times)) return;
    last = last.then((_) => service.schedule(times)).catchError((Object error) {
      debugPrint('The reminders could not be set: $error');
    });
  }, fireImmediately: true);
});
