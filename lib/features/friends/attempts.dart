import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// For pages with buttons that need a connection: one at a time, with a
/// message when it didn't work.
mixin Attempts<T extends ConsumerStatefulWidget> on ConsumerState<T> {
  bool busy = false;
  String? note;

  /// Runs [action] and shows the message it returns, if any.
  Future<void> attempt(Future<String?> Function() action) async {
    if (busy) return;
    setState(() {
      busy = true;
      note = null;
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
    });
  }

  Widget noteLine() => note == null
      ? const SizedBox.shrink()
      : Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Semantics(
            liveRegion: true,
            child: Text(note!, textAlign: TextAlign.center),
          ),
        );
}
