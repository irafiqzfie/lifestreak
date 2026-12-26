import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart' show TimeOfDay;

import '../../core/clock.dart';
import '../../core/store.dart';
import '../habits/habits_controller.dart';
import 'reminder_service.dart';

/// The time of the daily reminder, or null while it's off.
class ReminderController extends Notifier<TimeOfDay?> {
  static const _key = 'reminder_time';
  static const usual = TimeOfDay(hour: 20, minute: 0);

  @override
  TimeOfDay? build() {
    final saved = ref.watch(storeProvider).read(_key);
    final match = RegExp(r'^([01]\d|2[0-3]):([0-5]\d)$')
        .firstMatch(saved is String ? saved : '');
    return match == null
        ? null
        : TimeOfDay(hour: int.parse(match[1]!), minute: int.parse(match[2]!));
  }

  /// Switches the reminder on. False when the phone doesn't allow it.
  Future<bool> turnOn() async {
    if (!await ref.read(reminderServiceProvider)!.allow()) return false;
    await setTime(usual);
    return true;
  }

  Future<void> setTime(TimeOfDay time) {
    state = time;
    String two(int n) => n.toString().padLeft(2, '0');
    return ref
        .read(storeProvider)
        .write(_key, '${two(time.hour)}:${two(time.minute)}');
  }

  Future<void> turnOff() {
    state = null;
    return ref.read(storeProvider).remove(_key);
  }
}

final reminderProvider = NotifierProvider<ReminderController, TimeOfDay?>(
  ReminderController.new,
);

/// When to remind over the next 30 days. Today is left out once every habit
/// is done, so a finished day stays quiet.
final reminderTimesProvider = Provider<List<DateTime>>((ref) {
  final time = ref.watch(reminderProvider);
  final today = ref.watch(todayProvider);
  final (any, finished) = ref.watch(
    habitsProvider.select(
      (state) => (
        state.habits.isNotEmpty,
        state.habits.every((habit) => state.isDone(habit.id, today)),
      ),
    ),
  );
  if (time == null || !any) return const [];
  final now = ref.read(nowProvider)();
  return [
    for (var i = finished ? 1 : 0; i < 30; i++)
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
      debugPrint('The reminder could not be set: $error');
    });
  }, fireImmediately: true);
});
