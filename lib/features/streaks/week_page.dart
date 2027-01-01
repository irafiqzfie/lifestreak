import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/day.dart';
import '../../core/icons.dart';
import '../../core/progress.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../challenges/challenge.dart';
import '../challenges/challenge_page.dart';
import '../habits/habits_controller.dart';
import '../moments/marks.dart';
import '../moments/review_page.dart';
import '../moments/round_page.dart';
import '../stats/stats_page.dart';
import '../titles/titles.dart';
import '../titles/titles_page.dart';

/// Name, days in a row, and colour of each badge.
const streakBadges = [
  ('Bronze', 7, Color(0xFFEDB07C)),
  ('Silver', 30, Color(0xFFCFD8DB)),
  ('Gold', 100, Color(0xFFF6CF57)),
];

/// The last seven days, every habit's streak, and the badges.
class WeekPage extends ConsumerWidget {
  const WeekPage({super.key});

  static Future<void> open(BuildContext context) =>
      Navigator.of(context)
          .push(MaterialPageRoute<void>(builder: (_) => const WeekPage()));

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final progress = ref.watch(progressProvider);
    final habits = ref.watch(allHabitsProvider).habits;
    final today = progress.today;
    final lastWeek = lastWeekStart(ref);
    final change = progress.weekScore - progress.lastWeekScore;
    return SubPage(
      title: 'Your week',
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text('${progress.weekScore}', style: display(72, height: 1)),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      change == 0
                          ? 'Same as the 7 days before'
                          : '${change.abs()} ${change > 0 ? 'more' : 'fewer'} than the 7 days before',
                      textAlign: TextAlign.right,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    Muted(
                      count(
                        progress.perfectDays(today - 6, today),
                        'perfect day',
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        WeekBars(progress, to: today),
        const SizedBox(height: 14),
        Panel(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 4),
          child: Column(
            children: [
              MoreRow(
                name: 'Round',
                note: switch (ref.watch(marksProvider).round) {
                  null => 'Pick 7, 14 or 30 days',
                  final round when round.isOver(today) => 'Finished',
                  final round =>
                    'Day ${round.dayNumber(today)} of ${round.length}',
                },
                onTap: () => RoundPage.open(context),
              ),
              MoreRow(
                name: 'Challenge',
                note: switch (ref.watch(challengeStateProvider)) {
                  null => 'Set yourself a goal',
                  final state =>
                    '${state.done} of ${state.challenge.target}'
                        '${state.isOpen ? '' : ', finished'}',
                },
                onTap: () => ChallengePage.open(context),
              ),
              if (progress.activeDays(lastWeek, lastWeek + 6) > 0)
                MoreRow(
                  name: 'Last week',
                  note: '${lastWeek.short} to ${(lastWeek + 6).short}',
                  onTap: () => ReviewPage.open(context, ref),
                ),
              MoreRow(
                name: 'Statistics',
                note: 'What goes well, and when',
                onTap: () => StatsPage.open(context),
              ),
              MoreRow(
                name: 'Titles',
                note:
                    ref.watch(wornTitleProvider)?.title ??
                    'Earned by what you do',
                onTap: () => TitlesPage.open(context, ref),
              ),
            ],
          ),
        ),
        const SectionTitle('Streaks'),
        Panel(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 4),
          child: Column(
            children: [
              if (habits.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 16),
                  child: Muted('Add a habit to start a streak', size: 15),
                ),
              for (final habit in habits)
                MergeSemantics(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: 60),
                    child: Row(
                      children: [
                        LineIcon(habitIcon(habit.icon), size: 25),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                habit.name,
                                style: const TextStyle(
                                  fontSize: 17,
                                  height: 1.25,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              Muted(
                                'Best ${count(progress.bestHabitStreak(habit.id), 'day')}',
                              ),
                            ],
                          ),
                        ),
                        Text(
                          '${progress.habitStreak(habit.id)}',
                          style: display(24),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 24),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final (name, goal, colour) in streakBadges)
              Expanded(
                child: StreakBadge(
                  name: name,
                  goal: goal,
                  colour: colour,
                  best: progress.bestDayStreak,
                  current: progress.dayStreak,
                ),
              ),
          ],
        ),
      ],
    );
  }
}

/// The seven days up to [to].
class WeekBars extends StatelessWidget {
  const WeekBars(this.progress, {super.key, required this.to});
  final Progress progress;
  final Day to;

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    final days = [for (var d = to - 6; d <= to; d += 1) d];
    return Panel(
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 14),
      child: Row(
        children: [
          for (final (i, day) in days.indexed) ...[
            if (i > 0) const SizedBox(width: 6),
            Expanded(
              child: Semantics(
                label:
                    '${day.long}, ${progress.doneOn(day)} of ${progress.totalOn(day)} habits',
                excludeSemantics: true,
                child: Column(
                  children: [
                    _bar(context, day, i),
                    const SizedBox(height: 8),
                    Text(
                      day.weekdayShort,
                      textScaler: TextScaler.noScaling,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: day == progress.today ? p.text : p.muted,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  /// Comes up from below, one day after the other.
  Widget _bar(BuildContext context, Day day, int place) {
    const height = 184.0, least = 40.0;
    final done = progress.doneOn(day), total = progress.totalOn(day);
    final perfect = progress.isPerfect(day);
    return Container(
      height: height,
      alignment: Alignment.bottomCenter,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: Palette.of(context).inset,
        borderRadius: BorderRadius.circular(20),
      ),
      child: done == 0
          ? null
          : Grow(
              place: place,
              builder: (context, up) => Transform.translate(
                offset: Offset(0, height * (1 - up)),
                child: Container(
                  height: (height * done / total).clamp(least, height),
                  alignment: Alignment.topCenter,
                  padding: const EdgeInsets.only(top: 11),
                  decoration: BoxDecoration(
                    color: perfect ? Palette.deepGreen : Palette.green,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    '$done',
                    textScaler: TextScaler.noScaling,
                    style: display(
                      17,
                      height: 1,
                      color: perfect ? Colors.white : Palette.ink,
                    ),
                  ),
                ),
              ),
            ),
    );
  }
}

/// A badge for a run of active days. It stays once earned.
class StreakBadge extends StatelessWidget {
  const StreakBadge({
    super.key,
    required this.name,
    required this.goal,
    required this.colour,
    required this.best,
    required this.current,
  });
  final String name;
  final int goal, best, current;
  final Color colour;

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    final earned = best >= goal;
    return MergeSemantics(
      child: Column(
        children: [
          SizedBox(
            width: 76,
            height: 76,
            child: Stack(
              fit: StackFit.expand,
              children: [
                if (earned)
                  DecoratedBox(
                    decoration: BoxDecoration(
                      color: colour,
                      shape: BoxShape.circle,
                    ),
                  )
                else
                  Padding(
                    padding: const EdgeInsets.all(3.5),
                    child: Grow(
                      to: current / goal,
                      builder: (context, value) => CircularProgressIndicator(
                        value: value,
                        strokeWidth: 7,
                        strokeCap: StrokeCap.round,
                        color: Palette.green,
                        backgroundColor: p.idle,
                      ),
                    ),
                  ),
                Center(
                  child: Text(
                    '$goal',
                    textScaler: TextScaler.noScaling,
                    style: display(
                      goal < 100 ? 26 : 20,
                      height: 1,
                      color: earned ? Palette.ink : p.text,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Text(name, style: const TextStyle(fontWeight: FontWeight.w700)),
          Muted(earned ? 'Earned' : '${count(goal - current, 'day')} left'),
        ],
      ),
    );
  }
}
