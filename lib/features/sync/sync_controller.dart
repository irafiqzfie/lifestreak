import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../account/account_service.dart';
import '../habits/habits_controller.dart';
import '../moments/marks.dart';
import 'journal.dart';
import 'sync_remote.dart';

enum SyncStatus {
  /// Not signed in, or accounts are unavailable.
  off,
  syncing,
  synced,

  /// The last try failed. Changes wait on the device.
  waiting,

  /// The habits on this device belong to a different account.
  otherAccount,
}

/// Replaced in main(). Null when accounts are unavailable.
final syncRemoteProvider = Provider<SyncRemote?>((ref) => null);

final syncProvider = NotifierProvider<SyncController, SyncStatus>(
  SyncController.new,
);

/// Keeps this device and the account the same: sends what changed here, then
/// fetches what changed elsewhere. Runs on signing in, on reopening the app,
/// and shortly after each change.
class SyncController extends Notifier<SyncStatus> {
  Timer? _soon;
  Future<void>? _running;
  bool _again = false, _held = false;

  @override
  SyncStatus build() {
    _held = false;
    final remote = ref.watch(syncRemoteProvider);
    final account = ref.watch(accountProvider);
    if (remote == null || account == null) return SyncStatus.off;

    final journal = ref.watch(journalProvider);
    final lifecycle = AppLifecycleListener(onResume: sync);
    journal.onChange = _syncSoon;
    ref.onDispose(() {
      lifecycle.dispose();
      _soon?.cancel();
      journal.onChange = null;
    });
    if (journal.owner != null && journal.owner != account.id) {
      return SyncStatus.otherAccount;
    }
    scheduleMicrotask(sync);
    return SyncStatus.syncing;
  }

  void _syncSoon() {
    _soon?.cancel();
    _soon = Timer(const Duration(seconds: 2), sync);
  }

  /// Swaps the habits on this device for the signed-in account's.
  Future<void> useThisAccount() async {
    await ref.read(habitsProvider.notifier).clear();
    ref.invalidateSelf();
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
      if (!ref.mounted || _held) return;
      final account = ref.read(accountProvider)?.id;
      final remote = ref.read(syncRemoteProvider);
      if (account == null || remote == null) return;
      if (state == SyncStatus.otherAccount) return;
      state = SyncStatus.syncing;
      try {
        await _exchange(remote, account);
        if (!ref.mounted) return;
        if (ref.read(accountProvider)?.id != account) continue;
        state = SyncStatus.synced;
      } catch (error) {
        debugPrint('Sync failed: $error');
        if (!ref.mounted) return;
        if (ref.read(accountProvider)?.id != account) continue;
        state = SyncStatus.waiting;
        return;
      }
    } while (_again);
  }

  Future<void> _exchange(SyncRemote remote, String account) async {
    final journal = ref.read(journalProvider);
    final habits = ref.read(habitsProvider.notifier);
    final marks = ref.read(marksProvider.notifier);
    // Signing out or switching account half way must not mix two people.
    bool stillSame() =>
        ref.mounted &&
        ref.read(accountProvider)?.id == account &&
        journal.owner == account;

    if (journal.owner == null) {
      await journal.claim(account, [
        ...habits.everyChange(),
        ...marks.everyChange(),
      ]);
    }
    final sending = <String, String>{}, sendingMarks = <String, String>{};
    journal.waiting.forEach((change, time) {
      (SyncJournal.markOf(change) == null ? sending : sendingMarks)[change] =
          time;
    });
    final out = habits.rowsFor(sending);
    // Habits go first, because history rows point at them.
    if (out.habits.isNotEmpty) {
      await remote.push(SyncTable.habits, account, out.habits);
    }
    if (!stillSame()) return;
    if (out.logs.isNotEmpty) {
      await remote.push(SyncTable.logs, account, out.logs);
    }
    if (!stillSame()) return;
    await journal.sent(sending);

    final cursor = journal.cursor;
    final habitRows = await remote.pull(SyncTable.habits, account, cursor);
    final logRows = await remote.pull(SyncTable.logs, account, cursor);
    if (!stillSame()) return;
    await habits.applyRemote(habitRows, logRows, journal.isWaiting);
    DateTime? newest;
    for (final row in [...habitRows, ...logRows]) {
      final time = DateTime.parse(row['synced_at'] as String);
      if (newest == null || time.isAfter(newest)) newest = time;
    }
    if (newest != null) {
      await journal.reached(newest.toUtc().toIso8601String());
    }

    if (!stillSame()) return;
    if (sendingMarks.isNotEmpty) {
      await remote.pushMarks(account, marks.marksFor(sendingMarks));
      if (!stillSame()) return;
      await journal.sent(sendingMarks);
    }
    final fromAccount = await remote.pullMarks(account);
    if (!stillSame()) return;
    await marks.applyRemote(fromAccount, journal.isWaiting);
  }
}
