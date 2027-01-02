import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/clock.dart';
import '../../core/day.dart';
import '../../core/widgets.dart';
import '../friends/friends_controller.dart';
import 'habit.dart';
import 'habits_controller.dart';
import 'today_page.dart';

/// A habit to tick on [day], my own or shared with a friend.
class HabitTile extends ConsumerStatefulWidget {
  const HabitTile({
    super.key,
    required this.habit,
    required this.day,
    required this.done,
    this.streak,
    this.resting,
    this.quiet = false,
    this.onChanged,
    this.onEdit,
  });
  final Habit habit;
  final Day day;
  final bool done;

  /// Left out where who did it matters more.
  final int? streak;

  /// What to say instead while the habit rests, such as "Next on Monday".
  final String? resting;

  /// See [HabitRow.quiet].
  final bool quiet;
  final VoidCallback? onChanged, onEdit;

  @override
  ConsumerState<HabitTile> createState() => _HabitTileState();
}

class _HabitTileState extends ConsumerState<HabitTile> {
  bool _asking = false;

  void _tap() {
    final Habit(:id, :partner) = widget.habit;
    if (partner != null &&
        ref.read(friendsProvider.notifier).needsAsking(id, widget.day)) {
      Feel.choose();
      setState(() => _asking = !_asking);
      return;
    }
    _toggle();
  }

  void _toggle() {
    final Habit(:id, :partner) = widget.habit;
    widget.done ? Feel.choose() : Feel.mark();
    setState(() => _asking = false);
    if (partner == null) {
      ref.read(habitsProvider.notifier).toggle(id, widget.day);
    } else {
      ref.read(friendsProvider.notifier).toggle(id, widget.day);
    }
    widget.onChanged?.call();
  }

  /// The line below the name.
  String? _note() {
    final Habit(:id, :partner) = widget.habit;
    if (!widget.done && widget.resting != null) return widget.resting;
    if (partner == null) {
      return switch (widget.streak) {
        null => null,
        0 => 'Start a streak',
        final days => count(days, 'day'),
      };
    }
    final friends = ref.watch(friendsProvider);
    final habit = friends.shared[id];
    if (habit == null) return null;
    final friend = friends.friendOf(habit);
    final mine = habit.doneBy(friends.me!, widget.day);
    final theirs = friend != null && habit.doneBy(friend.id, widget.day);
    final apart = habit.isApart(widget.day);
    if (theirs && !mine && !apart) return 'Done by $partner, counts for both';
    if (widget.streak case final streak?) {
      final today = widget.day == ref.watch(todayProvider);
      return !widget.done && today && friends.isSnoozed(habit, widget.day)
          ? '$partner sent a reminder'
          : theirs && !mine
          ? 'Done by $partner, your turn'
          : streak == 0
          ? 'Start a streak with $partner'
          : '${count(streak, 'day')} with $partner';
    }
    if (friend != null && !habit.joined.containsKey(friend.id)) {
      return '$partner hasn’t joined yet';
    }
    return theirs
        ? mine
              ? 'Done by $partner and you'
              : 'Done by $partner, not by you'
        : mine
        ? apart
              ? 'Done by you, not by $partner'
              : 'Done by you, counts for both'
        : 'Not done yet';
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      HabitRow(
        habit: widget.habit,
        done: widget.done,
        quiet: widget.quiet,
        note: _note(),
        onTap: _tap,
        onEdit: widget.onEdit,
      ),
      Reveal(
        child: !_asking || !widget.done
            ? null
            : Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Semantics(
                  container: true,
                  liveRegion: true,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('You both ticked this. Undo it for both?'),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: SmallButton(
                              'Undo',
                              quiet: true,
                              onTap: _toggle,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: SmallButton(
                              'Keep it',
                              onTap: () => setState(() => _asking = false),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
      ),
    ],
  );
}
