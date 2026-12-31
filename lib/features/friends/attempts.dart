import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/motion.dart';

/// For pages with buttons that need a connection: one at a time, with a
/// message when it didn't work.
mixin Attempts<T extends ConsumerStatefulWidget> on ConsumerState<T> {
  bool busy = false;
  String? note;

  /// Set by an action whose message is good news.
  bool good = false;
  int _problems = 0;

  /// Runs [action] and shows the message it returns, if any.
  Future<void> attempt(Future<String?> Function() action) async {
    if (busy) return;
    setState(() {
      busy = true;
      note = null;
      good = false;
    });
    String? result;
    try {
      result = await action();
    } catch (error) {
      debugPrint('Friends: $error');
      result = 'That didn’t work. Check your connection and try again.';
    }
    if (!mounted) return;
    setState(() {
      busy = false;
      note = result;
      if (result != null && !good) _problems++;
    });
  }

  Widget noteLine() => Notice(
    note,
    problems: _problems,
    padding: const EdgeInsets.symmetric(vertical: 12),
  );
}
