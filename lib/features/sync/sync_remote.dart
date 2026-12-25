import 'package:cloud_firestore/cloud_firestore.dart';

typedef Row = Map<String, dynamic>;

/// The two kinds of rows an account holds.
enum SyncTable { habits, logs }

/// Where an account's habits are kept. When two devices change the same thing
/// the later change wins, and a deleted habit stays deleted.
abstract class SyncRemote {
  Future<void> push(SyncTable table, String account, List<Row> rows);

  /// Every row changed since [cursor], and possibly some older ones.
  Future<List<Row>> pull(SyncTable table, String account, String? cursor);
}

/// Keeps habits in Cloud Firestore, laid out to stay within its free plan:
///
/// - `users/<account>/habits/<habit>`: one document for each habit
/// - `users/<account>/years/<habit>_<year>`: a year of that habit's days, so
///   that opening the app on a new phone reads a few documents, not thousands
class FirebaseSyncRemote implements SyncRemote {
  const FirebaseSyncRemote(this._db);
  final FirebaseFirestore _db;

  // Firestore otherwise waits for a connection for as long as it takes.
  static const _patience = Duration(seconds: 30);
  static const _fromServer = GetOptions(source: Source.server);

  CollectionReference<Row> _habits(String account) =>
      _db.collection('users/$account/habits');
  CollectionReference<Row> _years(String account) =>
      _db.collection('users/$account/years');

  /// Habit ids can hold characters that Firestore doesn't allow in names.
  static String _name(String habit) => Uri.encodeComponent(habit);

  static bool _isOlder(Row row, Object? than) =>
      than is String &&
      DateTime.parse(row['changed_at'] as String)
          .isBefore(DateTime.parse(than));

  @override
  Future<void> push(SyncTable table, String account, List<Row> rows) =>
      switch (table) {
        SyncTable.habits => _pushHabits(account, rows),
        SyncTable.logs => _pushLogs(account, rows),
      };

  Future<void> _pushHabits(String account, List<Row> rows) async {
    const batch = 100;
    for (var i = 0; i < rows.length; i += batch) {
      final some = rows.skip(i).take(batch).toList();
      await _db
          .runTransaction((change) async {
            final saved = <Row?>[
              for (final row in some)
                (await change.get(_habits(account).doc(_name(row['id']))))
                    .data(),
            ];
            for (final (i, row) in some.indexed) {
              final old = saved[i];
              if (old != null &&
                  (old['deleted'] == true ||
                      _isOlder(row, old['changed_at']))) {
                continue;
              }
              change.set(_habits(account).doc(_name(row['id'])), {
                ...row,
                'synced_at': FieldValue.serverTimestamp(),
              });
            }
          })
          .timeout(_patience);
    }
    // After the habit is marked as deleted no device adds to its history.
    for (final row in rows) {
      if (row['deleted'] != true) continue;
      await _erase(_years(account).where('habit_id', isEqualTo: row['id']));
    }
  }

  Future<void> _pushLogs(String account, List<Row> rows) async {
    final years = <(String, String), List<Row>>{};
    for (final row in rows) {
      final year = (row['date'] as String).substring(0, 4);
      years.putIfAbsent((row['habit_id'] as String, year), () => []).add(row);
    }
    for (final MapEntry(key: (habit, year), value: days) in years.entries) {
      final document = _years(account).doc('${_name(habit)}_$year');
      await _db
          .runTransaction((change) async {
            final owner = await change.get(_habits(account).doc(_name(habit)));
            final saved = await change.get(document);
            if (!owner.exists || owner.data()!['deleted'] == true) return;
            final old = saved.data()?['days'] as Map? ?? const {};
            final newer = {
              for (final row in days)
                if (!_isOlder(row, old[_dayOf(row)]?['changed_at']))
                  _dayOf(row): {
                    'completed': row['completed'],
                    'changed_at': row['changed_at'],
                  },
            };
            if (newer.isEmpty) return;
            change.set(document, {
              'habit_id': habit,
              'year': year,
              'days': newer,
              'synced_at': FieldValue.serverTimestamp(),
            }, SetOptions(merge: true));
          })
          .timeout(_patience);
    }
  }

  static String _dayOf(Row row) => (row['date'] as String).substring(5);

  @override
  Future<List<Row>> pull(
    SyncTable table,
    String account,
    String? cursor,
  ) async {
    Query<Row> query = switch (table) {
      SyncTable.habits => _habits(account),
      SyncTable.logs => _years(account),
    };
    if (cursor != null) {
      // Looks back a little, for changes still being saved last time.
      final from = DateTime.parse(cursor).subtract(const Duration(minutes: 5));
      query = query.where(
        'synced_at',
        isGreaterThanOrEqualTo: Timestamp.fromDate(from),
      );
    }
    final found = await query.get(_fromServer).timeout(_patience);
    return [
      for (final document in found.docs)
        ...switch (table) {
          SyncTable.habits => [_withTime(document.data())],
          SyncTable.logs => _daysIn(_withTime(document.data())),
        },
    ];
  }

  static Row _withTime(Row data) => {
    ...data,
    'synced_at': (data['synced_at'] as Timestamp)
        .toDate()
        .toUtc()
        .toIso8601String(),
  };

  static Iterable<Row> _daysIn(Row year) => [
    for (final MapEntry(:key, :value) in (year['days'] as Map).entries)
      {
        'habit_id': year['habit_id'],
        'date': '${year['year']}-$key',
        'completed': value['completed'],
        'changed_at': value['changed_at'],
        'synced_at': year['synced_at'],
      },
  ];

  /// Deletes everything the account holds.
  Future<void> erase(String account) async {
    await _erase(_years(account));
    await _erase(_habits(account));
  }

  Future<void> _erase(Query<Row> query) async {
    const most = 400; // Firestore takes up to 500 changes at once.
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
