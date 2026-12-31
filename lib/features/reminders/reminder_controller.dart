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

  /// iPhones keep at most 64 waiting messages, so there has to be a limit.
  static const most = 6;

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

/// When to remind over the coming days. Today is left out once every habit
/// is done, so a finished day stays quiet.
final reminderTimesProvider = Provider<List<DateTime>>((ref) {
  final times = ref.watch(remindersProvider);
  final today = ref.watch(todayProvider);
  final (any, finished) = ref.watch(
    allHabitsProvider.select(
      (state) => (
        state.habits.isNotEmpty,
        state.habits.every((habit) => state.isDone(habit.id, today)),
      ),
    ),
  );
  if (times.isEmpty || !any) return const [];
  final now = ref.read(nowProvider)();
  final days = (60 ~/ times.length).clamp(1, 30);
  return [
    for (var i = finished ? 1 : 0; i < days; i++)
      for (final time in times)
        if (DateTime(
              today.year,
              today.month,
              today.dayOfMonth + i,
              time.hour,
              time.minute,
            )
            case final at when at.isAfter(now))
          at,
  ];
});

/// Hands the times to the phone whenever they change.
final reminderSchedulerProvider = Provider<void>((ref) {
  final service = ref.watch(reminderServiceProvider);
  if (service == null) return;
  var last = Future<void>.value();
  ref.listen(reminderTimesProvider, (_, times) {
    last = last.then((_) => service.schedule(times)).catchError((Object error) {
      debugPrint('The reminders could not be set: $error');
    });
  }, fireImmediately: true);
});
