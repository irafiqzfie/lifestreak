import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/clock.dart';
import '../../core/day.dart';
import '../../core/store.dart';

/// What this device still has to send, and where it got to when fetching.
///
/// Saved on the device, so changes made offline are sent later even if the app
/// was closed in between.
class SyncJournal {
  SyncJournal(this._store, this._now) {
    final saved = _store.read(_key);
    if (saved is! String) return;
    try {
      final data = jsonDecode(saved) as Map<String, dynamic>;
      _owner = data['owner'] as String?;
      _cursor = data['cursor'] as String?;
      _waiting.addAll((data['waiting'] as Map).cast<String, String>());
    } catch (error) {
      // Starting over is safe: everything is sent and fetched again.
      debugPrint('The sync journal could not be read: $error');
    }
  }

  static const _key = 'sync_journal';

  final Store _store;
  final DateTime Function() _now;
  String? _owner, _cursor;
  final Map<String, String> _waiting = {};

  /// Called after every new local change.
  VoidCallback? onChange;

  /// The account whose habits are on this device.
  String? get owner => _owner;

  /// The server time of the newest row fetched so far.
  String? get cursor => _cursor;

  /// The changes to send, each with the time it was made.
  Map<String, String> get waiting => Map.unmodifiable(_waiting);

  static String habit(String id) => 'habit:$id';
  static const _mark = 'mark:';
  static String mark(String key) => '$_mark$key';

  /// The mark a change is about, or null when it is about something else.
  static String? markOf(String change) =>
      change.startsWith(_mark) ? change.substring(_mark.length) : null;
  static String log(String id, Day day) => 'log:${day.key}:$id';

  bool isWaiting(String change) => _waiting.containsKey(change);

  Future<void> _save() => _store.write(
    _key,
    jsonEncode({'owner': _owner, 'cursor': _cursor, 'waiting': _waiting}),
  );

  /// Notes local changes. Without an account there is nothing to send.
  Future<void> record(Iterable<String> changes) async {
    if (_owner == null) return;
    final time = _now().toUtc().toIso8601String();
    for (final change in changes) {
      _waiting[change] = time;
    }
    await _save();
    onChange?.call();
  }

  /// Links this device to an account, with everything already on it to send.
  /// Those changes count as old, so edits already in the account win.
  Future<void> claim(String owner, Iterable<String> existing) {
    _owner = owner;
    _cursor = null;
    for (final change in existing) {
      _waiting[change] = '2000-01-01T00:00:00.000Z';
    }
    return _save();
  }

  /// Forgets changes that were sent, unless they were made again meanwhile.
  Future<void> sent(Map<String, String> changes) {
    changes.forEach((change, time) {
      if (_waiting[change] == time) _waiting.remove(change);
    });
    return _save();
  }

  Future<void> reached(String cursor) {
    _cursor = cursor;
    return _save();
  }

  Future<void> forget() {
    _owner = _cursor = null;
    _waiting.clear();
    return _store.remove(_key);
  }
}

final journalProvider = Provider<SyncJournal>(
  (ref) => SyncJournal(ref.watch(storeProvider), ref.watch(nowProvider)),
);
