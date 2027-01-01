import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/day.dart';
import '../../core/icons.dart';
import '../../core/progress.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../habits/habit.dart';
import '../habits/habits_controller.dart';
import '../settings/settings_controller.dart';
import 'stats.dart';

/// "73%".
String percent(double rate) => '${(rate * 100).round()}%';

/// How often things get done, over all habits or for [habit] alone.
class StatsPage extends ConsumerStatefulWidget {
  const StatsPage({super.key, this.habit});

  /// The id of one habit, or null for all of them.
  final String? habit;

  static Future<void> open(BuildContext context, {String? habit}) =>
      Navigator.of(
        context,
      ).push(MaterialPageRoute<void>(builder: (_) => StatsPage(habit: habit)));

  @override
  ConsumerState<StatsPage> createState() => _StatsPageState();
}

class _StatsPageState extends ConsumerState<StatsPage> {
  StatSpan _span = StatSpan.days90;

  @override
  Widget build(BuildContext context) {
    final all = ref.watch(allHabitsProvider);
    final one = all.habits.where((h) => h.id == widget.habit).firstOrNull;
    final whole = ref.watch(progressProvider);
    final today = whole.today;
    Progress only(Habit habit) => all.progress(today, [habit]);
    final progress = one == null ? whole : only(one);
    final title = one?.name ?? 'Statistics';
    final first = progress.firstDay;
    if (first == null || first == today) {
      return SubPage(
        title: title,
        children: const [
          SizedBox(height: 40),
          Muted(
            'Come back tomorrow. There’ll be a whole day to look at.',
            size: 16,
            align: TextAlign.center,
          ),
        ],
      );
    }

    final to = today - 1, from = _span.start(today, first);
    final rate = progress.rate(from, to);
    final sunday = ref.watch(
      settingsProvider.select((s) => s.weekStartsSunday),
    );
    // Only next to a stretch of the same length.
    final length = _span.length;
    final before = length != null && first <= from - length
        ? progress.rate(from - length, from - 1)
        : null;
    return SubPage(
      title: title,
      children: [
        Choices(
          fit: true,
          options: {for (final span in StatSpan.values) span: span.tab},
          value: _span,
          onPick: (span) => setState(() => _span = span),
        ),
        const SizedBox(height: 18),
        Rolling(
          rate == null ? '–' : percent(rate),
          value: rate == null ? null : (rate * 100).round(),
          textAlign: TextAlign.center,
          style: display(72, height: 1),
        ),
        const SizedBox(height: 4),
        Text(
          rate == null
              ? 'Only rest days in this time'
              : one == null
              ? '${progress.score(from, to)} of '
                    '${count(progress.chances(from, to), 'habit')} done'
              : 'Done on ${progress.score(from, to)} of '
                    '${count(progress.chances(from, to), 'day')}',
          textAlign: TextAlign.center,
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
        Muted(
          before == null || rate == null
              ? 'Since ${from.short}'
                    '${from.year == today.year ? '' : ' ${from.year}'}, '
                    'up to yesterday'
              : percent(before) == percent(rate)
              ? 'The same as the ${_ago(length!)} before'
              : '${rate > before ? 'Up' : 'Down'} from ${percent(before)} in '
                    'the ${_ago(length!)} before',
          align: TextAlign.center,
        ),
        const SizedBox(height: 18),
        _Trend(
          // Starts over with nothing picked when the bars change.
          key: ValueKey((_span, from)),
          progress: progress,
          bars: stretches(_span, from, to),
        ),
        const SectionTitle('Days of the week'),
        _Weekdays(progress: progress, from: from, to: to, sunday: sunday),
        if (one == null) ...[
          const SectionTitle('Your habits'),
          Panel(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 4),
            child: Column(
              children: [
                for (final (habit, rate) in [
                  for (final habit in all.habits)
                    (habit, only(habit).rate(from, to)),
                ]..sort((a, b) => (b.$2 ?? -1).compareTo(a.$2 ?? -1)))
                  _HabitLine(habit: habit, rate: rate),
              ],
            ),
          ),
        ],
        const SectionTitle('Best so far'),
        _Records(progress: progress, sunday: sunday, single: one != null),
      ],
    );
  }

  static String _ago(int days) => days == 365 ? 'year' : '$days days';
}

/// One bar for each stretch of time. Tap one to read it.
class _Trend extends StatefulWidget {
  const _Trend({super.key, required this.progress, required this.bars});
  final Progress progress;
  final List<Stretch> bars;

  @override
  State<_Trend> createState() => _TrendState();
}

class _TrendState extends State<_Trend> {
  late int _picked = widget.bars.length - 1;

  void _pick(int i) {
    if (i == _picked) return;
    Feel.choose();
    setState(() => _picked = i);
  }

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    final bars = widget.bars, progress = widget.progress;
    final picked = bars[_picked.clamp(0, bars.length - 1)];
    String describe(Stretch s) {
      final all = progress.chances(s.from, s.to);
      return all == 0
          ? 'Nothing was planned'
          : '${percent(progress.score(s.from, s.to) / all)}, '
                '${progress.score(s.from, s.to)} of $all';
    }

    return Panel(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            container: true,
            liveRegion: true,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Rolling(
                  picked.name,
                  value: _picked,
                  align: Alignment.centerLeft,
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Muted(describe(picked)),
              ],
            ),
          ),
          const SizedBox(height: 14),
          LayoutBuilder(
            builder: (context, box) {
              final step = box.maxWidth / bars.length;
              final width = (step - (bars.length > 20 ? 3 : 6)).clamp(
                3.0,
                28.0,
              );
              void at(Offset place) =>
                  _pick((place.dx / step).floor().clamp(0, bars.length - 1));
              return GestureDetector(
                behavior: HitTestBehavior.opaque,
                excludeFromSemantics: true,
                onTapDown: (details) => at(details.localPosition),
                onHorizontalDragUpdate: (details) => at(details.localPosition),
                child: SizedBox(
                  height: 132,
                  child: Row(
                    children: [
                      for (final (i, bar) in bars.indexed)
                        Expanded(
                          child: Semantics(
                            button: true,
                            selected: i == _picked,
                            label: '${bar.name}, ${describe(bar)}',
                            onTap: () => _pick(i),
                            child: Center(
                              child: _Bar(
                                width: width,
                                height: 132,
                                rate: progress.rate(bar.from, bar.to) ?? 0,
                                colour: i == _picked ? p.text : Palette.green,
                                // All of them are up within a moment.
                                place: i * 8 ~/ bars.length,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              );
            },
          ),
          const SizedBox(height: 8),
          ExcludeSemantics(
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Flexible(child: Muted(_edge(bars.first.from), size: 13)),
                const SizedBox(width: 12),
                Flexible(child: Muted(_edge(bars.last.to), size: 13)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  String _edge(Day day) => day.year == widget.progress.today.year
      ? day.short
      : '${day.short} ${day.year}';
}

/// A bar that rises from the bottom of its track.
class _Bar extends StatelessWidget {
  const _Bar({
    required this.width,
    required this.height,
    required this.rate,
    required this.colour,
    this.place = 0,
  });
  final double width, height, rate;
  final Color colour;
  final int place;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(width / 2 < 10 ? width / 2 : 10);
    return Container(
      width: width,
      height: height,
      alignment: Alignment.bottomCenter,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: Palette.of(context).inset,
        borderRadius: radius,
      ),
      child: Grow(
        to: rate,
        place: place,
        builder: (context, rate) => AnimatedContainer(
          duration: motion(context, Pace.quick),
          height: rate == 0 ? 0 : (height * rate).clamp(width, height),
          decoration: BoxDecoration(color: colour, borderRadius: radius),
        ),
      ),
    );
  }
}

class _Weekdays extends StatelessWidget {
  const _Weekdays({
    required this.progress,
    required this.from,
    required this.to,
    required this.sunday,
  });
  final Progress progress;
  final Day from, to;
  final bool sunday;

  @override
  Widget build(BuildContext context) {
    final rates = weekdayRates(progress, from, to);
    final days = to.number - from.number + 1;
    final extremes = weekdayExtremes(rates, days);
    return Panel(
      padding: const EdgeInsets.fromLTRB(14, 16, 14, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Text(switch (extremes) {
              (:final best, :final hardest) =>
                '${weekdayNames[best - 1]}s go best, '
                    '${weekdayNames[hardest - 1]}s are hardest',
              null when days < 21 => 'A few more weeks will tell',
              null => 'Every day goes about the same',
            }, style: const TextStyle(fontWeight: FontWeight.w700)),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              for (var i = 0; i < 7; i++)
                Expanded(
                  child: _day(
                    context,
                    sunday ? (i + 6) % 7 + 1 : i + 1,
                    i,
                    rates,
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _day(
    BuildContext context,
    int weekday,
    int place,
    Map<int, double?> rates,
  ) {
    final name = weekdayNames[weekday - 1], rate = rates[weekday];
    Text small(String text, Color colour) => Text(
      text,
      textScaler: TextScaler.noScaling,
      style: TextStyle(
        fontSize: 13,
        fontWeight: FontWeight.w600,
        color: colour,
      ),
    );
    final p = Palette.of(context);
    return Semantics(
      label: '$name, ${rate == null ? 'nothing planned' : percent(rate)}',
      excludeSemantics: true,
      child: Column(
        children: [
          small(rate == null ? '' : percent(rate), p.text),
          const SizedBox(height: 6),
          _Bar(
            width: 28,
            height: 96,
            rate: rate ?? 0,
            colour: Palette.green,
            place: place,
          ),
          const SizedBox(height: 8),
          small(name.substring(0, 3), p.muted),
        ],
      ),
    );
  }
}

class _HabitLine extends StatelessWidget {
  const _HabitLine({required this.habit, required this.rate});
  final Habit habit;
  final double? rate;

  @override
  Widget build(BuildContext context) => Press(
    label:
        '${habit.name}, ${rate == null ? 'nothing to count yet' : percent(rate!)}. '
        'See its statistics',
    onTap: () => StatsPage.open(context, habit: habit.id),
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 11),
      child: Row(
        children: [
          LineIcon(habitIcon(habit.icon), size: 25),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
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
                    const SizedBox(width: 10),
                    Text(
                      rate != null
                          ? percent(rate!)
                          : habit.plan.isPaused
                          ? 'Paused'
                          : 'New',
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ],
                ),
                const SizedBox(height: 7),
                Meter(rate ?? 0),
              ],
            ),
          ),
          const SizedBox(width: 10),
          LineIcon(Ico.go, size: 20, color: Palette.of(context).muted),
        ],
      ),
    ),
  );
}

class _Records extends StatelessWidget {
  const _Records({
    required this.progress,
    required this.sunday,
    required this.single,
  });
  final Progress progress;
  final bool sunday, single;

  @override
  Widget build(BuildContext context) {
    final best = records(progress, sunday: sunday);
    final first = progress.firstDay!, today = progress.today;
    String year(Day day) => day.year == today.year ? '' : ' ${day.year}';
    final lines = [
      (
        'Longest streak',
        count(progress.bestDayStreak, 'day'),
        'Now ${count(progress.dayStreak, 'day')}',
      ),
      if (best != null) ...[
        if (!single)
          (
            'Best day',
            count(best.day.$2, 'habit'),
            '${best.day.$1.long}${year(best.day.$1)}',
          ),
        (
          'Best week',
          single ? count(best.week.$2, 'day') : count(best.week.$2, 'habit'),
          'From ${best.week.$1.short}${year(best.week.$1)}',
        ),
        (
          'Best month',
          single ? count(best.month.$2, 'day') : count(best.month.$2, 'habit'),
          '${monthNames[best.month.$1.month - 1]} ${best.month.$1.year}',
        ),
      ],
      if (!single)
        (
          'Perfect days',
          '${progress.perfectDays(first, today)}',
          'Every habit done',
        ),
      (
        'In total',
        single
            ? count(progress.score(first, today), 'day')
            : count(progress.score(first, today), 'habit'),
        'Since ${first.short}${year(first)}',
      ),
    ];
    return Panel(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 4),
      child: Column(
        children: [
          for (final (name, value, note) in lines)
            MergeSemantics(
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 60),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            name,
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
                    const SizedBox(width: 12),
                    Text(value, style: display(18)),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}
