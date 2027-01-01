import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/store.dart';
import '../habits/habits_controller.dart';
import '../reminders/reminder_controller.dart';
import 'shop.dart';

const freeHabits = 3, freeReminders = 1;

/// Whether this person has Pro.
///
/// The last answer is kept on the device, so Pro still works offline.
class ProController extends Notifier<bool> {
  static const _key = 'pro';

  Shop get _shop => ref.read(shopProvider)!;

  @override
  bool build() {
    final shop = ref.watch(shopProvider);
    if (shop != null) {
      final changes = shop.changes.listen((_) => refresh());
      final lifecycle = AppLifecycleListener(onResume: refresh);
      ref.onDispose(() {
        changes.cancel();
        lifecycle.dispose();
      });
      scheduleMicrotask(refresh);
    }
    return ref.watch(storeProvider).read(_key) == true;
  }

  Future<void> _set(bool pro) {
    state = pro;
    final store = ref.read(storeProvider);
    return pro ? store.write(_key, true) : store.remove(_key);
  }

  Future<void> refresh() async {
    try {
      final owned = await _shop.owned();
      if (ref.mounted) await _set(owned);
    } catch (error) {
      debugPrint('Pro could not be checked: $error');
    }
  }

  Future<BuyResult> buy() async {
    final result = await _shop.buy();
    if (result == BuyResult.bought) await _set(true);
    return result;
  }

  Future<bool> restore() async {
    final owned = await _shop.restore();
    await _set(owned);
    return owned;
  }
}

final proProvider = NotifierProvider<ProController, bool>(ProController.new);

/// Without Pro, new habits and reminders stop at the free number. Anything
/// already there stays, also after Pro ends. Where Pro isn't sold, there is
/// no limit.
final canAddHabitProvider = Provider<bool>(
  (ref) =>
      ref.watch(shopProvider) == null ||
      ref.watch(proProvider) ||
      ref.watch(allHabitsProvider.select((s) => s.habits.length)) < freeHabits,
);

/// Friends come with Pro. Friends already made stay, as habits do.
final canAddFriendProvider = Provider<bool>(
  (ref) => ref.watch(shopProvider) == null || ref.watch(proProvider),
);

/// Exporting comes with Pro.
final canExportProvider = Provider<bool>(
  (ref) => ref.watch(shopProvider) == null || ref.watch(proProvider),
);
final canAddReminderProvider = Provider<bool>(
  (ref) =>
      ref.watch(shopProvider) == null ||
      ref.watch(proProvider) ||
      ref.watch(remindersProvider.select((r) => r.length)) < freeReminders,
);
