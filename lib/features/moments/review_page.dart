import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/clock.dart';
import '../../core/day.dart';
import '../../core/icons.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../habits/habits_controller.dart';
import '../settings/settings_controller.dart';
import '../streaks/week_page.dart';
import 'figures.dart';
import 'marks.dart';

/// The first day of the last whole week.
Day lastWeekStart(WidgetRef ref) =>
    ref
        .watch(todayProvider)
        .startOfWeek(
          sunday: ref.watch(settingsProvider.select((s) => s.weekStartsSunday)),
        ) -
    7;

/// Looks back on the last whole week.
class ReviewPage extends ConsumerWidget {
  const ReviewPage(this.from, {super.key});
  final Day from;

  /// Opens the page, and stops offering this week on Today.
  static Future<void> open(BuildContext context, WidgetRef ref) {
    final from =
        ref
            .read(todayProvider)
            .startOfWeek(sunday: ref.read(settingsProvider).weekStartsSunday) -
        7;
    if (ref.read(marksProvider).reviewed != from) {
      ref.read(marksProvider.notifier).setReviewed(from);
    }
    return Navigator.of(context)
        .push(MaterialPageRoute<void>(builder: (_) => ReviewPage(from)));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final progress = ref.watch(progressProvider);
    final to = from + 6;
    final score = progress.score(from, to);
    final change = score - progress.score(from - 7, from - 1);
    final first = progress.firstDay;
    final starred = ref.watch(marksProvider).meaningful;
    final habits = [
      for (final habit in ref.watch(allHabitsProvider).habits)
        (habit, progress.habitDays(habit.id, from, to)),
    ]..sort((a, b) => b.$2.compareTo(a.$2));
    return SubPage(
      title: 'Last week',
      children: [
        Text('$score', textAlign: TextAlign.center, style: display(72)),
        Text(
          first == null || from <= first
              ? 'habits done'
              : change == 0
              ? 'habits done, same as the week before'
              : 'habits done, ${change.abs()} '
                    '${change > 0 ? 'more' : 'fewer'} than the week before',
          textAlign: TextAlign.center,
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
        Muted('${from.short} to ${to.short}', align: TextAlign.center),
        const SizedBox(height: 16),
        WeekBars(progress, to: to),
        const SizedBox(height: 18),
        Figures({
          'active days': progress.activeDays(from, to),
          'perfect days': progress.perfectDays(from, to),
          'meaningful days': starred
              .where((day) => from <= day && day <= to)
              .length,
        }),
        const SectionTitle('Your habits'),
        Panel(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 4),
          child: Column(
            children: [
              for (final (habit, days) in habits)
                MergeSemantics(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: 52),
                    child: Row(
                      children: [
                        LineIcon(habitIcon(habit.icon), size: 25),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            habit.name,
                            style: const TextStyle(
                              fontSize: 17,
                              height: 1.25,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Muted(count(days, 'day'), size: 15),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 24),
        BigButton('On to this week', onTap: () => Navigator.of(context).pop()),
      ],
    );
  }
}
