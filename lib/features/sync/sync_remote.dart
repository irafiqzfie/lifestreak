import 'package:supabase_flutter/supabase_flutter.dart';

typedef Row = Map<String, dynamic>;

/// The two tables an account's habits are kept in.
enum SyncTable {
  habits('user_id,id'),
  logs('user_id,habit_id,date', name: 'habit_logs');

  const SyncTable(this.identity, {this._name});

  /// The columns that identify a row.
  final String identity;
  final String? _name;
  String get table => _name ?? 'habits';
}

abstract class SyncRemote {
  Future<void> push(SyncTable table, String account, List<Row> rows);

  /// Every row changed since [cursor], oldest change first.
  Future<List<Row>> pull(SyncTable table, String account, String? cursor);
}

class SupabaseSyncRemote implements SyncRemote {
  const SupabaseSyncRemote(this._client);
  final SupabaseClient _client;

  static const _batch = 500;

  @override
  Future<void> push(SyncTable table, String account, List<Row> rows) async {
    for (var i = 0; i < rows.length; i += _batch) {
      await _client.from(table.table).upsert([
        for (final row in rows.skip(i).take(_batch))
          {...row, 'user_id': account},
      ], onConflict: table.identity);
    }
  }

  @override
  Future<List<Row>> pull(
    SyncTable table,
    String account,
    String? cursor,
  ) async {
    final rows = <Row>[];
    while (true) {
      var query = _client.from(table.table).select().eq('user_id', account);
      if (cursor != null) {
        // Looks back a little, for rows that were still being saved last time.
        final from = DateTime.parse(cursor)
            .subtract(const Duration(minutes: 5));
        query = query.gte('synced_at', from.toIso8601String());
      }
      var ordered = query.order('synced_at', ascending: true);
      for (final column in table.identity.split(',').skip(1)) {
        ordered = ordered.order(column, ascending: true);
      }
      final page = await ordered.range(rows.length, rows.length + _batch - 1);
      rows.addAll(page);
      if (page.length < _batch) return rows;
    }
  }
}
