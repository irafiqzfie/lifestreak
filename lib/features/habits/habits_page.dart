import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/icons.dart';
import '../../core/plan.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../moments/marks.dart';
import '../reminders/reminder_controller.dart';
import 'habit.dart';
import 'habit_form.dart';
import 'habits_controller.dart';

/// Every habit, also paused ones, to drag into order or open.
class HabitsPage extends ConsumerWidget {
  const HabitsPage({super.key});

  static Future<void> open(BuildContext context) =>
      Navigator.of(context)
          .push(MaterialPageRoute<void>(builder: (_) => const HabitsPage()));

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = Palette.of(context);
    final habits = ref.watch(allHabitsProvider).habits;
    final reminders = ref.watch(habitRemindersProvider);
    String note(Habit habit) => habit.plan.isPaused
        ? 'Paused'
        : [
            describeDays(habit.plan.days),
            if (reminders[habit.id] case final time?)
              'reminder at ${time.format(context)}',
          ].join(', ');
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: maxContentWidth),
            child: CustomScrollView(
              slivers: [
                const SliverPadding(
                  padding: EdgeInsets.fromLTRB(16, 10, 16, 14),
                  sliver: SliverToBoxAdapter(
                    child: Column(
                      children: [
                        SubPageHead('Your habits'),
                        Muted(
                          'Drag the lines to change the order, or tap a habit '
                          'to change it.',
                          align: TextAlign.center,
                        ),
                      ],
                    ),
                  ),
                ),
                SliverPadding(
                  padding: EdgeInsets.fromLTRB(
                    16,
                    0,
                    16,
                    28 + MediaQuery.paddingOf(context).bottom,
                  ),
                  sliver: SliverReorderableList(
                    itemCount: habits.length,
                    onReorderStart: (_) => Feel.choose(),
                    onReorderItem: (from, to) {
                      final ids = [for (final habit in habits) habit.id];
                      ids.insert(to, ids.removeAt(from));
                      Feel.mark();
                      ref.read(marksProvider.notifier).setOrder(ids);
                    },
                    proxyDecorator: (child, _, animation) => ScaleTransition(
                      scale: animation.drive(Tween(begin: 1, end: 1.03)),
                      child: child,
                    ),
                    itemBuilder: (context, i) => Padding(
                      key: ValueKey(habits[i].id),
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Panel(
                        padding: const EdgeInsets.fromLTRB(18, 2, 6, 2),
                        child: Row(
                          children: [
                            Expanded(
                              child: HabitLink(
                                habit: habits[i],
                                note: note(habits[i]),
                                arrow: false,
                                onTap: () =>
                                    HabitForm.open(context, habit: habits[i]),
                              ),
                            ),
                            ReorderableDragStartListener(
                              index: i,
                              child: Semantics(
                                label: 'Move ${habits[i].name}',
                                child: SizedBox.square(
                                  dimension: 52,
                                  child: Center(
                                    child: LineIcon(Ico.drag, color: p.muted),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// A habit that opens something, instead of being ticked.
class HabitLink extends StatelessWidget {
  const HabitLink({
    super.key,
    required this.habit,
    required this.note,
    required this.onTap,
    this.arrow = true,
  });
  final Habit habit;
  final String note;
  final VoidCallback onTap;
  final bool arrow;

  @override
  Widget build(BuildContext context) => Press(
    label: '${habit.name}, $note, edit',
    onTap: onTap,
    child: ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 60),
      child: Row(
        children: [
          LineIcon(habitIcon(habit.icon), size: 25),
          const SizedBox(width: 12),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    habit.name,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 17,
                      height: 1.25,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Muted(note),
                ],
              ),
            ),
          ),
          if (arrow) ...[
            const SizedBox(width: 12),
            LineIcon(Ico.go, size: 20, color: Palette.of(context).muted),
            const SizedBox(width: 9),
          ],
        ],
      ),
    ),
  );
}
