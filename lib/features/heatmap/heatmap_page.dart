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
import '../settings/settings_controller.dart';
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
    final ramp = green ? greenRamp : redToGreenRamp;
    final blocks = blocksFor(range, progress.today, sunday: sunday);
    final (across, gap, radius) = switch (range) {
      HeatRange.days90 => (1, 4.0, 6.0),
      HeatRange.week || HeatRange.month => (1, 6.0, 12.0),
      HeatRange.quarter => (2, 4.0, 6.0),
      HeatRange.year => (3, 3.0, 3.5),
    };
    const between = 14.0;
    return Panel(
      color: Colors.white,
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          LayoutBuilder(
            builder: (context, box) => Wrap(
              spacing: between,
              runSpacing: between,
              children: [
                for (final block in blocks)
                  SizedBox(
                    width: ((box.maxWidth - between * (across - 1)) / across)
                        .floorToDouble(),
                    child: HeatGrid(
                      block: block,
                      progress: progress,
                      ramp: ramp,
                      selected: selected,
                      onPick: onPick,
                      gap: gap,
                      radius: radius,
                      showNumbers:
                          range == HeatRange.week || range == HeatRange.month,
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              ExcludeSemantics(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const _Small('None'),
                      const SizedBox(width: 8),
                      for (final shade in ramp)
                        Container(
                          width: 14,
                          height: 14,
                          margin: const EdgeInsets.only(right: 4),
                          decoration: BoxDecoration(
                            color: shade,
                            borderRadius: BorderRadius.circular(4),
                          ),
                        ),
                      const SizedBox(width: 4),
                      const _Small('All'),
                    ],
                  ),
                ),
              ),
              Press(
                onTap: () => ref
                    .read(settingsProvider.notifier)
                    .setColours(
                      green ? HeatColours.redToGreen : HeatColours.green,
                    ),
                child: Container(
                  constraints: const BoxConstraints(minHeight: 44),
                  padding: const EdgeInsets.symmetric(vertical: 11),
                  child: Text(
                    green ? 'Use red to green' : 'Use green',
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: Palette.ink,
                      decoration: TextDecoration.underline,
                      decorationColor: Palette.ink,
                    ),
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

class _Small extends StatelessWidget {
  const _Small(this.text);
  final String text;

  @override
  Widget build(BuildContext context) =>
      Text(text, style: TextStyle(fontSize: 13, color: Palette.light.muted));
}

class _DayLine extends StatelessWidget {
  const _DayLine({required this.progress, required this.day});
  final Progress progress;
  final Day day;

  @override
  Widget build(BuildContext context) {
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
                        Text(
                          day == progress.today ? 'Today' : day.long,
                          style: const TextStyle(
                            fontSize: 18,
                            height: 1.25,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Muted(describeDay(progress, day)),
                      ],
                    ),
                  ),
                  if (total <= 7)
                    for (var i = 0; i < total; i++)
                      AnimatedContainer(
                        duration: motion(context, 250),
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
          if (canEdit) ...[
            const SizedBox(width: 10),
            RoundButton(
              icon: Ico.pen,
              label: 'Edit this day',
              onTap: () => DayPage.open(context, day),
            ),
          ],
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
                Expanded(child: Text('$streak-day streak', style: display(18))),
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
                      AnimatedContainer(
                        duration: motion(context, 350),
                        height: 14,
                        width: streak == 0
                            ? 0
                            : (w * streak.clamp(0, 100) / 100).clamp(14, w),
                        decoration: BoxDecoration(
                          color: Palette.green,
                          borderRadius: BorderRadius.circular(7),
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
