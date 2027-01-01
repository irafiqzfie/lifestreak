import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/clock.dart';
import '../../core/icons.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../habits/habit_form.dart';
import '../habits/habit_tile.dart';
import '../habits/habits_controller.dart';
import '../habits/perfect_day_page.dart';
import 'attempts.dart';
import 'avatar.dart';
import 'friends_controller.dart';
import 'friends_page.dart' show daysTogether;

/// The habits I share with one friend.
class TogetherPage extends ConsumerStatefulWidget {
  const TogetherPage(this.friend, {super.key});

  /// The friend's account.
  final String friend;

  static Future<void> open(BuildContext context, String friend) =>
      Navigator.of(context)
          .push(MaterialPageRoute<void>(builder: (_) => TogetherPage(friend)));

  @override
  ConsumerState<TogetherPage> createState() => _TogetherPageState();
}

class _TogetherPageState extends ConsumerState<TogetherPage> with Attempts {
  @override
  Widget build(BuildContext context) {
    final friends = ref.watch(friendsProvider);
    final friend = friends.accepted
        .where((f) => f.id == widget.friend)
        .firstOrNull;
    final shared = [
      for (final habit in friends.mine)
        if (habit.pair == friend?.pair) habit,
    ];
    if (friend == null || shared.isEmpty) {
      return const SubPage(
        title: 'Shared habits',
        children: [
          SizedBox(height: 40),
          Muted(
            'You’re not sharing any habits now.',
            size: 16,
            align: TextAlign.center,
          ),
        ],
      );
    }
    final p = Palette.of(context);
    final today = ref.watch(todayProvider);
    final name = friends.nameOf(friend);
    final days = daysTogether(friends, friend, ref);
    final ids = {for (final habit in shared) habit.id};
    final all = ref.watch(allHabitsProvider);
    // Only habits the friend takes part in, and hasn't done.
    final open = shared.where(
      (h) => !h.countsFor(friend.id, today) && h.joined.containsKey(friend.id),
    );
    final snoozed = friend.snoozeTo?.day == today.key;

    return SubPage(
      title: 'You and $name',
      children: [
        Center(
          child: Duo(
            me: friends.profile?.name ?? 'You',
            friend: name,
            friendId: friend.id,
            size: 104,
            edge: p.ground,
          ),
        ),
        const SizedBox(height: 10),
        Rolling(
          days == 0
              ? 'Start a streak together'
              : '${count(days, 'day')} in a row',
          value: days,
          textAlign: TextAlign.center,
          style: display(26),
        ),
        const SizedBox(height: 16),
        Panel(
          padding: const EdgeInsets.fromLTRB(18, 8, 14, 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              LiveColumn(
                wait: 260,
                children: [
                  for (final habit in all.habits)
                    if (ids.contains(habit.id))
                      HabitTile(
                        key: ValueKey(habit.id),
                        habit: habit,
                        day: today,
                        done: all.isDone(habit.id, today),
                        onChanged: () => PerfectDayPage.celebrate(context, ref),
                        onEdit: () => HabitForm.open(context, habit: habit),
                      ),
                ],
              ),
              Reveal(
                child: open.isEmpty
                    ? null
                    : Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const SizedBox(height: 8),
                          SmallButton(
                            snoozed ? 'Snooze sent' : 'Snooze $name',
                            icon: Ico.bell,
                            quiet: snoozed,
                            sent: snoozed,
                            onTap: snoozed || busy
                                ? null
                                : () => attempt(() async {
                                    await ref
                                        .read(friendsProvider.notifier)
                                        .snooze(open.first);
                                    Feel.mark();
                                    return null;
                                  }),
                          ),
                          noteLine(),
                          const SizedBox(height: 8),
                          Muted(
                            snoozed
                                ? '$name sees it when they open Lifestreak'
                                : 'One gentle reminder a day, shown in $name’s app',
                            align: TextAlign.center,
                          ),
                        ],
                      ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 22),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Column(
            children: [
              Row(
                children: [
                  Expanded(child: Text('Last 4 weeks', style: display(18))),
                  for (final (label, shade) in const [('one', 2), ('both', 5)])
                    Padding(
                      padding: const EdgeInsets.only(left: 10),
                      child: Row(
                        children: [
                          _Dot(p.greens[shade], size: 13),
                          const SizedBox(width: 6),
                          Muted(label),
                        ],
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              Semantics(
                label: 'Which days one or both of you did a shared habit',
                child: GridView.count(
                  crossAxisCount: 14,
                  mainAxisSpacing: 5,
                  crossAxisSpacing: 5,
                  shrinkWrap: true,
                  padding: EdgeInsets.zero,
                  physics: const NeverScrollableScrollPhysics(),
                  children: [
                    for (var day = today - 27; day <= today; day += 1)
                      _Dot(switch ([friends.me!, friend.id]
                          .where((who) => shared.any((h) => h.doneBy(who, day)))
                          .length) {
                        0 => p.idle,
                        1 => p.greens[2],
                        _ => p.greens[5],
                      }),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        BigButton(
          'Share another habit',
          quiet: true,
          onTap: () => HabitForm.open(context, friend: friend),
        ),
      ],
    );
  }
}

class _Dot extends StatelessWidget {
  const _Dot(this.colour, {this.size});
  final Color colour;
  final double? size;

  @override
  Widget build(BuildContext context) => AnimatedContainer(
    duration: motion(context, Pace.move),
    width: size,
    height: size,
    decoration: BoxDecoration(color: colour, shape: BoxShape.circle),
  );
}
