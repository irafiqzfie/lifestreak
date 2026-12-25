import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/day.dart';
import '../../core/widgets.dart';
import '../heatmap/heat_grid.dart';
import 'habits_controller.dart';
import 'today_page.dart';

/// Fills in or corrects a day that has passed.
class DayPage extends ConsumerWidget {
  const DayPage(this.day, {super.key});
  final Day day;

  static Future<void> open(BuildContext context, Day day) =>
      Navigator.of(context)
          .push(MaterialPageRoute<void>(builder: (_) => DayPage(day)));

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(habitsProvider);
    return SubPage(
      title: day.long,
      children: [
        Muted(
          describeDay(ref.watch(progressProvider), day),
          align: TextAlign.center,
        ),
        const SizedBox(height: 14),
        Panel(
          padding: const EdgeInsets.fromLTRB(18, 5, 14, 5),
          child: Column(
            children: [
              for (final habit in state.habits)
                HabitRow(
                  key: ValueKey(habit.id),
                  habit: habit,
                  done: state.isDone(habit.id, day),
                  onTap: () =>
                      ref.read(habitsProvider.notifier).toggle(habit.id, day),
                ),
            ],
          ),
        ),
        const SizedBox(height: 24),
        BigButton('Done', onTap: () => Navigator.of(context).pop()),
      ],
    );
  }
}
