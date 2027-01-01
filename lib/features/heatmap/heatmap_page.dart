import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/clock.dart';
import '../../core/day.dart';
import '../../core/icons.dart';
import '../../core/progress.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../habits/day_page.dart';
import '../habits/habits_controller.dart';
import '../home/home_shell.dart';
import '../moments/marks.dart';
import '../settings/settings_controller.dart';
import '../stats/stats_page.dart';
import '../streaks/week_page.dart';
import 'heat_grid.dart';
import 'ranges.dart';

class HeatmapPage extends ConsumerStatefulWidget {
  const HeatmapPage({super.key});

  @override
  ConsumerState<HeatmapPage> createState() => _HeatmapPageState();
}

class _HeatmapPageState extends ConsumerState<HeatmapPage>
    with AutomaticKeepAliveClientMixin {
  HeatRange _range = HeatRange.days90;

  /// The chosen day, or null to follow today.
  Day? _picked;

  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final today = ref.watch(todayProvider);
    final progress = ref.watch(progressProvider);
    final settings = ref.watch(settingsProvider);
    final start = _range.start(today);
    final perfect = progress.perfectDays(start, today);
    final selected = _picked ?? today;
    return MainPageList(
      children: [
        PageHead(
          over: '${_range.title}, ${count(perfect, 'perfect day')}',
          title: count(progress.score(start, today), 'point'),
          value: progress.score(start, today),
          trailing: const SettingsButton(),
        ),
        const SizedBox(height: 14),
        Choices(
          fit: true,
          options: {for (final range in HeatRange.values) range: range.tab},
          value: _range,
          onPick: (range) => setState(() {
            _range = range;
            // Keep the marked day inside the view.
            if (_picked case final day? when day < range.start(today)) {
              _picked = null;
            }
          }),
        ),
        const SizedBox(height: 14),
        _HeatCard(
          range: _range,
          progress: progress,
          selected: selected,
          sunday: settings.weekStartsSunday,
          colours: settings.colours,
          onPick: (day) => setState(() => _picked = day == today ? null : day),
        ),
        const SizedBox(height: 14),
        _DayLine(progress: progress, day: selected),
        const SizedBox(height: 14),
        _StreakCard(streak: progress.dayStreak),
        const SizedBox(height: 14),
        Panel(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 4),
          child: MoreRow(
            name: 'Statistics',
            note: 'What goes well, and when',
            onTap: () => StatsPage.open(context),
          ),
        ),
      ],
    );
  }
}

class _HeatCard extends ConsumerWidget {
  const _HeatCard({
    required this.range,
    required this.progress,
    required this.selected,
    required this.sunday,
    required this.colours,
    required this.onPick,
  });
  final HeatRange range;
  final Progress progress;
  final Day selected;
  final bool sunday;
  final HeatColours colours;
  final ValueChanged<Day> onPick;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final green = colours == HeatColours.green;
    final p = Palette.of(context);
    final ramp = green ? p.greens : p.redToGreens;
    return Panel(
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          HeatBlocks(
            range: range,
            today: progress.today,
            counts: progress,
            describe: (day) => describeDay(progress, day),
            ramp: ramp,
            selected: selected,
            sunday: sunday,
            marked: ref.watch(marksProvider).meaningful,
            onPick: onPick,
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: ExcludeSemantics(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Row(
                      children: [
                        const Muted('None', size: 13),
                        const SizedBox(width: 8),
                        for (final shade in ramp)
                          AnimatedContainer(
                            duration: motion(context, Pace.move),
                            width: 14,
                            height: 14,
                            margin: const EdgeInsets.only(right: 4),
                            decoration: BoxDecoration(
                              color: shade,
                              borderRadius: BorderRadius.circular(4),
                            ),
                          ),
                        const SizedBox(width: 4),
                        const Muted('All', size: 13),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Press(
                label: green ? 'Use red to green' : 'Use green',
                onTap: () {
                  Feel.choose();
                  ref
                      .read(settingsProvider.notifier)
                      .setColours(
                        green ? HeatColours.redToGreen : HeatColours.green,
                      );
                },
                child: Container(
                  width: 44,
                  height: 44,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: p.inset,
                    shape: BoxShape.circle,
                  ),
                  child: _Dots(
                    green
                        ? [p.redToGreens[0], p.redToGreens[4], p.redToGreens[5]]
                        : [p.greens[2], p.greens[4], p.greens[5]],
                    edge: p.inset,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Three dots in the colours that a tap changes the heatmap to.
class _Dots extends StatelessWidget {
  const _Dots(this.colours, {required this.edge});
  final List<Color> colours;

  /// The button's own colour, which keeps the dots apart.
  final Color edge;

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: 28,
    child: Stack(
      children: [
        for (final (i, at) in const [
          Alignment(0, -.9),
          Alignment(-1, .8),
          Alignment(1, .8),
        ].indexed)
          Align(
            alignment: at,
            child: AnimatedContainer(
              duration: motion(context, Pace.move),
              width: 15,
              height: 15,
              decoration: BoxDecoration(
                color: colours[i],
                shape: BoxShape.circle,
                border: Border.all(
                  color: edge,
                  width: 1.5,
                  strokeAlign: BorderSide.strokeAlignOutside,
                ),
              ),
            ),
          ),
      ],
    ),
  );
}

class _DayLine extends ConsumerWidget {
  const _DayLine({required this.progress, required this.day});
  final Progress progress;
  final Day day;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final starred = ref.watch(marksProvider).meaningful.contains(day);
    final done = progress.doneOn(day), total = progress.totalOn(day);
    final canEdit = day < progress.today && progress.firstDay != null;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: Row(
        children: [
          Expanded(
            child: Semantics(
              container: true,
              liveRegion: true,
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Rolling(
                          day == progress.today ? 'Today' : day.long,
                          value: day.number,
                          align: Alignment.centerLeft,
                          style: const TextStyle(
                            fontSize: 18,
                            height: 1.25,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Muted(
                          '${describeDay(progress, day)}'
                          '${starred ? ', meaningful' : ''}',
                        ),
                      ],
                    ),
                  ),
                  if (total <= 7)
                    for (var i = 0; i < total; i++)
                      AnimatedContainer(
                        duration: motion(context, Pace.move),
                        width: 18,
                        height: 18,
                        margin: const EdgeInsets.only(left: 5),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: i < done
                              ? Palette.green
                              : Palette.of(context).idle,
                        ),
                      )
                  else
                    Text('$done/$total', style: display(20)),
                ],
              ),
            ),
          ),
          const SizedBox(width: 10),
          RoundButton(
            icon: Ico.star,
            label: 'Meaningful day',
            on: starred,
            onTap: () {
              starred ? Feel.choose() : Feel.mark();
              ref.read(marksProvider.notifier).toggleMeaningful(day);
            },
          ),
          Reveal(
            sideways: true,
            child: !canEdit
                ? null
                : Padding(
                    padding: const EdgeInsets.only(left: 10),
                    child: RoundButton(
                      icon: Ico.pen,
                      label: 'Edit this day',
                      onTap: () => DayPage.open(context, day),
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}

class _StreakCard extends StatelessWidget {
  const _StreakCard({required this.streak});
  final int streak;

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    return Press(
      onTap: () => WeekPage.open(context),
      child: Panel(
        padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
        child: Column(
          children: [
            Row(
              children: [
                Expanded(
                  child: Rolling(
                    '$streak-day streak',
                    value: streak,
                    align: Alignment.centerLeft,
                    style: display(18),
                  ),
                ),
                const Text(
                  'Your week',
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
                ),
                const SizedBox(width: 4),
                const LineIcon(Ico.go, size: 18),
              ],
            ),
            const SizedBox(height: 14),
            LayoutBuilder(
              builder: (context, box) {
                final w = box.maxWidth;
                return SizedBox(
                  height: 38,
                  child: Stack(
                    children: [
                      Container(
                        height: 14,
                        decoration: BoxDecoration(
                          color: p.inset,
                          borderRadius: BorderRadius.circular(7),
                        ),
                      ),
                      Grow(
                        to: streak == 0
                            ? 0
                            : (w * streak.clamp(0, 100) / 100).clamp(14, w),
                        builder: (context, width) => Container(
                          height: 14,
                          width: width,
                          decoration: BoxDecoration(
                            color: Palette.green,
                            borderRadius: BorderRadius.circular(7),
                          ),
                        ),
                      ),
                      for (final at in const [7, 30])
                        Positioned(
                          left: w * at / 100,
                          top: 3,
                          child: Container(
                            width: 3,
                            height: 8,
                            decoration: BoxDecoration(
                              color: streak >= at ? Palette.ink : p.text,
                              borderRadius: BorderRadius.circular(2),
                            ),
                          ),
                        ),
                      Positioned(
                        left: w * .02,
                        bottom: 0,
                        child: const Muted('Bronze', size: 13),
                      ),
                      Positioned(
                        left: w * .26,
                        bottom: 0,
                        child: const Muted('Silver', size: 13),
                      ),
                      const Positioned(
                        right: 0,
                        bottom: 0,
                        child: Muted('Gold at 100', size: 13),
                      ),
                    ],
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}
