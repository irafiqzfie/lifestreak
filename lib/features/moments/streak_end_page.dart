import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/day.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../habits/day_page.dart';
import '../habits/habits_controller.dart';
import '../streaks/week_page.dart';
import 'figures.dart';
import 'marks.dart';

/// A calm goodbye to a streak that ended, before the next one starts.
class StreakEndPage extends ConsumerWidget {
  const StreakEndPage(this.from, this.to, {super.key});
  final Day from, to;

  static Future<void> open(BuildContext context, Day from, Day to) =>
      Navigator.of(
        context,
      ).push(MaterialPageRoute<void>(builder: (_) => StreakEndPage(from, to)));

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final progress = ref.watch(progressProvider);
    void close() => Navigator.of(context).pop();
    final ended = progress.endedStreak;
    if (ended?.to != to) {
      // The missed day was filled in after all.
      return SubPage(
        title: 'Your streak',
        children: [
          const SizedBox(height: 40),
          Text(
            progress.dayStreak > 0
                ? '${count(progress.dayStreak, 'day')}, and still going'
                : 'Nothing to close here',
            textAlign: TextAlign.center,
            style: display(28),
          ),
          const SizedBox(height: 28),
          BigButton('Carry on', onTap: close),
        ],
      );
    }
    final length = ended!.days, missed = ended.missed;
    final badge = streakBadges.where((b) => length >= b.$2).lastOrNull;
    return SubPage(
      title: 'A streak ended',
      children: [
        const SizedBox(height: 24),
        Text(
          '$length',
          textAlign: TextAlign.center,
          style: display(120, height: 1),
        ),
        Text('days in a row', textAlign: TextAlign.center, style: display(24)),
        const SizedBox(height: 4),
        Muted(
          '${from.short} to ${to.short}',
          size: 16,
          align: TextAlign.center,
        ),
        const SizedBox(height: 28),
        Figures({
          'habits done': progress.score(from, to),
          'perfect days': progress.perfectDays(from, to),
        }),
        const SizedBox(height: 28),
        Text(
          '${badge == null ? '' : 'Your ${badge.$1} badge stays. '}'
          'Every one of these days still counts, and they stay on your '
          'heatmap. ${progress.doneOn(progress.today) > 0 ? 'Today’s tick has already started the next one.' : 'The next streak starts with one tick.'}',
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 17),
        ),
        const SizedBox(height: 28),
        BigButton(
          'Close this streak',
          onTap: () {
            ref.read(marksProvider.notifier).closeStreak(to);
            close();
          },
        ),
        // Filling in one day only helps when that is all that was missed.
        if (missed.length == 1 && progress.today - 7 <= missed.single)
          BigButton(
            'I just forgot to tick '
            '${missed.single == progress.today - 1 ? 'yesterday' : weekdayNames[missed.single.weekday - 1]}',
            quiet: true,
            onTap: () => DayPage.open(context, missed.single),
          ),
      ],
    );
  }
}
