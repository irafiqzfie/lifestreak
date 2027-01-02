import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/clock.dart';
import '../../core/day.dart';
import '../../core/icons.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../challenges/challenge_page.dart';
import '../home/home_shell.dart';
import '../moments/daily_message.dart';
import '../moments/moment_card.dart';
import '../moments/round_page.dart';
import '../streaks/week_page.dart';
import 'dial.dart';
import 'habit.dart';
import 'habit_form.dart';
import 'habit_tile.dart';
import 'habits_controller.dart';
import 'habits_page.dart';
import 'perfect_day_page.dart';

class TodayPage extends ConsumerWidget {
  const TodayPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final today = ref.watch(todayProvider);
    final state = ref.watch(allHabitsProvider);
    final progress = ref.watch(progressProvider);
    final any = state.habits.isNotEmpty;
    final habits = [
      for (final habit in state.habits)
        if (state.isOn(habit, today)) habit,
    ];
    final resting = [
      for (final habit in state.habits)
        if (!state.isOn(habit, today)) habit,
    ];
    final done = [for (final habit in habits) state.isDone(habit.id, today)];
    final n = done.where((d) => d).length;
    final left = habits.length - n;
    final message = dailyMessage(progress);
    final badge = n == 0
        ? null
        : streakBadges.where((b) => b.$2 == progress.dayStreak).firstOrNull;

    return MainPageList(
      children: [
        PageHead(
          over: today.long,
          title: 'Today',
          trailing: const SettingsButton(),
        ),
        const SizedBox(height: 12),
        _Summary(
          dial: Dial(
            icons: [for (final habit in habits) habitIcon(habit.icon)],
            done: done,
          ),
          done: n,
          total: habits.length,
          any: any,
          message: !any
              ? 'Nothing here yet'
              : habits.isEmpty
              ? 'Rest day'
              : n == 0
              ? 'Tap one to start'
              : left == 0
              ? 'Perfect day'
              : '$left to go',
          week: progress.weekScore,
          streak: progress.dayStreak,
        ),
        const SizedBox(height: 14),
        const MomentCard(),
        Swap(
          id: (any, habits.isEmpty),
          child: !any
              ? const _FirstHabit()
              : habits.isEmpty
              ? const _DayOff()
              : Panel(
                  padding: const EdgeInsets.fromLTRB(18, 5, 14, 5),
                  child: _TodayList(
                    day: today,
                    ids: [for (final habit in habits) habit.id],
                    done: {
                      for (final (i, habit) in habits.indexed)
                        if (done[i]) habit.id,
                    },
                    builder: (context, order, quiet) => LiveColumn(
                      // The form closes first, so the change is seen.
                      wait: 260,
                      children: [
                        for (final habit in order.map(
                          (id) => habits.firstWhere((h) => h.id == id),
                        ))
                          HabitTile(
                            key: ValueKey(habit.id),
                            habit: habit,
                            day: today,
                            done: state.isDone(habit.id, today),
                            quiet: quiet.contains(habit.id),
                            streak: progress.habitStreak(habit.id),
                            onChanged: () =>
                                PerfectDayPage.celebrate(context, ref),
                            onEdit: () => HabitForm.open(context, habit: habit),
                          ),
                      ],
                    ),
                  ),
                ),
        ),
        Reveal(
          child: resting.isEmpty
              ? null
              : Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: _Resting(habits: resting, today: today),
                ),
        ),
        // Below the list, so it never pushes the habits away under a finger.
        Swap(
          id: message ?? any,
          child: message != null
              ? Padding(
                  padding: const EdgeInsets.only(top: 14),
                  child: Semantics(
                    container: true,
                    liveRegion: true,
                    child: Text(
                      message,
                      textAlign: TextAlign.center,
                      style: display(18),
                    ),
                  ),
                )
              // Makes way for the message, which would otherwise sit too low.
              : any
              ? const Padding(
                  padding: EdgeInsets.only(top: 12),
                  child: Muted(
                    'Hold a habit to edit it',
                    align: TextAlign.center,
                  ),
                )
              : const SizedBox.shrink(),
        ),
        if (state.habits.length > 1)
          Center(
            child: Press(
              label: 'Arrange your habits',
              onTap: () => HabitsPage.open(context),
              child: const SizedBox(
                height: 44,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    LineIcon(Ico.drag, size: 18, weight: 2.4),
                    SizedBox(width: 6),
                    Text(
                      'Arrange',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        const RoundCard(),
        const ChallengeCard(),
        Reveal(
          child: switch (badge) {
            (final name, final goal, final colour)? => Padding(
              padding: const EdgeInsets.only(top: 14),
              child: _NewBadge(name: name, goal: goal, colour: colour),
            ),
            null => null,
          },
        ),
      ],
    );
  }
}

/// Keeps finished habits at the end of the list, the last one finished at the
/// very end. The rest stay in the person's own order.
///
/// A habit only moves once the list has been left alone for a moment. Until
/// then a slip is undone in the same place, and quick taps down the list all
/// land on the right habit.
class _TodayList extends StatefulWidget {
  const _TodayList({
    required this.day,
    required this.ids,
    required this.done,
    required this.builder,
  });
  final Day day;

  /// Today's habits in the person's own order, and the finished ones.
  final List<String> ids;
  final Set<String> done;

  /// Gets the order to show, and the habits to mute.
  final Widget Function(BuildContext, List<String> order, Set<String> quiet)
  builder;

  @override
  State<_TodayList> createState() => _TodayListState();
}

class _TodayListState extends State<_TodayList> {
  static const _moment = Duration(milliseconds: 1000);

  /// The habits shown at the end.
  late var _last = _finished(const []);
  Timer? _timer;
  int _fingers = 0;

  /// The finished habits, those in [already] first and in that order.
  List<String> _finished(List<String> already) => [
    ...already.where(widget.done.contains),
    for (final id in widget.ids)
      if (widget.done.contains(id) && !already.contains(id)) id,
  ];

  @override
  void didUpdateWidget(_TodayList old) {
    super.didUpdateWidget(old);
    final stayed = widget.ids.where(old.ids.contains);
    if (widget.day != old.day ||
        !listEquals([...stayed], [...old.ids.where(widget.ids.contains)])) {
      // A new day, or a new order of their own: start afresh.
      _timer?.cancel();
      _last = _finished(const []);
      return;
    }
    _last = [
      ..._last.where(widget.ids.contains),
      // Done on a rest day, so new here: straight to the end.
      for (final id in widget.ids)
        if (widget.done.contains(id) && !old.ids.contains(id)) id,
    ];
    if (!setEquals(widget.done, old.done)) _wait();
  }

  void _wait() {
    _timer?.cancel();
    if (_fingers == 0) _timer = Timer(_moment, _settle);
  }

  void _settle() {
    final last = _finished(_last);
    if (!listEquals(last, _last)) setState(() => _last = last);
  }

  void _lift(PointerEvent _) {
    _fingers--;
    _wait();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Listener(
    onPointerDown: (_) {
      _fingers++;
      _timer?.cancel();
    },
    onPointerUp: _lift,
    onPointerCancel: _lift,
    child: widget.builder(context, [
      for (final id in widget.ids)
        if (!_last.contains(id)) id,
      ..._last,
    ], widget.done.intersection(_last.toSet())),
  );
}

/// Shown for the rest of the day on which a badge is earned.
class _NewBadge extends StatelessWidget {
  const _NewBadge({
    required this.name,
    required this.goal,
    required this.colour,
  });
  final String name;
  final int goal;
  final Color colour;

  @override
  Widget build(BuildContext context) => Press(
    label: '$name badge earned, $goal days in a row',
    onTap: () => WeekPage.open(context),
    child: Panel(
      padding: const EdgeInsets.all(14),
      child: Row(
        children: [
          Marked(
            on: true,
            appearAfter: Pace.move,
            builder: (context, fill, _) => Transform.scale(
              scale: fill,
              child: Container(
                width: 52,
                height: 52,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: colour,
                  shape: BoxShape.circle,
                ),
                child: Text(
                  '$goal',
                  textScaler: TextScaler.noScaling,
                  style: display(
                    goal < 100 ? 20 : 17,
                    height: 1,
                    color: Palette.ink,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('$name badge earned', style: display(18)),
                Muted('$goal days in a row'),
              ],
            ),
          ),
          LineIcon(Ico.go, size: 20, color: Palette.of(context).muted),
        ],
      ),
    ),
  );
}

class _Summary extends StatelessWidget {
  const _Summary({
    required this.dial,
    required this.done,
    required this.total,
    required this.any,
    required this.message,
    required this.week,
    required this.streak,
  });
  final Widget dial;
  final int done, total, week, streak;

  /// Whether there are any habits at all.
  final bool any;
  final String message;

  @override
  Widget build(BuildContext context) {
    Widget figure(int n, String name) => Expanded(
      flex: 2,
      child: MergeSemantics(
        child: Column(
          children: [
            Rolling.number(n, style: display(22, height: 1)),
            const SizedBox(height: 2),
            Muted(name, align: TextAlign.center),
          ],
        ),
      ),
    );
    return Column(
      children: [
        AspectRatio(
          aspectRatio: Dial.size.aspectRatio,
          child: Stack(
            fit: StackFit.expand,
            children: [
              dial,
              Align(
                alignment: Alignment.bottomCenter,
                child: Semantics(
                  container: true,
                  liveRegion: true,
                  label: '$done of $total habits done today. $message',
                  excludeSemantics: true,
                  child: FractionallySizedBox(
                    widthFactor: .52,
                    heightFactor: .62,
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.bottomCenter,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.baseline,
                            textBaseline: TextBaseline.alphabetic,
                            children: [
                              Rolling.number(
                                done,
                                style: display(88, height: .95),
                              ),
                              if (total > 0)
                                Text(
                                  '/$total',
                                  style: display(
                                    28,
                                    height: .95,
                                    color: Palette.of(context).muted,
                                  ),
                                ),
                            ],
                          ),
                          Rolling(
                            message,
                            style: const TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w700,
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
        const SizedBox(height: 10),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            figure(week, 'last 7 days'),
            if (any)
              Expanded(
                flex: 3,
                child: Press(
                  onTap: () => WeekPage.open(context),
                  child: Container(
                    height: 44,
                    alignment: Alignment.center,
                    padding: const EdgeInsets.fromLTRB(16, 0, 10, 0),
                    decoration: BoxDecoration(
                      color: Palette.of(context).surface,
                      borderRadius: BorderRadius.circular(22),
                    ),
                    child: const FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Row(
                        children: [
                          Text(
                            'Your week',
                            style: TextStyle(fontWeight: FontWeight.w700),
                          ),
                          SizedBox(width: 4),
                          LineIcon(Ico.go, size: 18, weight: 2.4),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            figure(streak, 'day streak'),
          ],
        ),
      ],
    );
  }
}

class HabitRow extends StatelessWidget {
  const HabitRow({
    super.key,
    required this.habit,
    required this.done,
    required this.onTap,
    this.note,
    this.quiet = false,
    this.onEdit,
  });
  final Habit habit;
  final bool done;

  /// Steps back, so what is left to do stands out.
  final bool quiet;

  /// The small line below the name.
  final String? note;
  final VoidCallback onTap;
  final VoidCallback? onEdit;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    return TweenAnimationBuilder<double>(
      tween: Tween(end: quiet ? 1 : 0),
      duration: motion(context, Pace.mark),
      builder: (context, back, _) =>
          _row(context, Color.lerp(palette.text, palette.muted, back)!, back),
    );
  }

  Widget _row(BuildContext context, Color colour, double back) {
    return Press(
      onTap: onTap,
      onLongPress: onEdit,
      longPressHint: onEdit == null ? null : 'Edit',
      label: note == null ? habit.name : '${habit.name}, $note',
      checked: done,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 60),
        child: Row(
          children: [
            LineIcon(habitIcon(habit.icon), size: 25, color: colour),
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
                      style: TextStyle(
                        color: colour,
                        fontSize: 17,
                        height: 1.25,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    if (note case final note?)
                      Rolling(
                        note,
                        align: Alignment.centerLeft,
                        style: TextStyle(
                          fontSize: 14,
                          color: Palette.of(context).muted,
                        ),
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 12),
            Opacity(
              opacity: 1 - .5 * back,
              child: TickCircle(done: done),
            ),
          ],
        ),
      ),
    );
  }
}

/// Fills from the middle, draws its tick, and sends out one ring.
class TickCircle extends StatelessWidget {
  const TickCircle({
    super.key,
    required this.done,
    this.size = 38,
    this.appearAfter,
  });
  final bool done;
  final double size;

  /// See [Marked.appearAfter].
  final int? appearAfter;

  @override
  Widget build(BuildContext context) {
    final ring = Palette.of(context).ring;
    return Marked(
      on: done,
      appearAfter: appearAfter,
      builder: (context, fill, burst) => CustomPaint(
        size: Size.square(size),
        painter: _TickPainter(fill, burst, ring),
      ),
    );
  }
}

class _TickPainter extends CustomPainter {
  const _TickPainter(this.fill, this.burst, this.ring);
  final double fill, burst;
  final Color ring;

  @override
  void paint(Canvas canvas, Size size) {
    final centre = size.center(Offset.zero), radius = size.width / 2;
    if (burst > 0) {
      canvas.drawCircle(
        centre,
        radius * (1 + .45 * Curves.easeOut.transform(burst)),
        Paint()
          ..color = Palette.green.withValues(alpha: .55 * (1 - burst))
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3 * (1 - burst),
      );
    }
    if (fill < 1) {
      canvas.drawCircle(
        centre,
        radius - 1,
        Paint()
          ..color = ring
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2,
      );
    }
    if (fill <= 0) return;
    canvas.drawCircle(centre, radius * fill, Paint()..color = Palette.green);
    // The tick is drawn like a pen would, once there's green behind it.
    final drawn = ((fill - .5) * 2).clamp(0.0, 1.0);
    const icon = 22.0;
    canvas
      ..translate(centre.dx, centre.dy)
      ..scale(fill)
      ..translate(-icon / 2, -icon / 2);
    Ico.check.paint(
      canvas,
      Offset.zero,
      icon,
      Palette.ink,
      weight: 3,
      drawn: drawn,
    );
  }

  @override
  bool shouldRepaint(_TickPainter old) =>
      old.fill != fill || old.burst != burst || old.ring != ring;
}

/// In place of the list when nothing counts today.
class _DayOff extends StatelessWidget {
  const _DayOff();

  @override
  Widget build(BuildContext context) => Panel(
    child: Column(
      children: [
        Text('A day off', style: display(20)),
        const SizedBox(height: 2),
        const Muted(
          'Nothing is planned today. Your streak is safe.',
          align: TextAlign.center,
          size: 15,
        ),
      ],
    ),
  );
}

/// The habits that don't count today, folded away. They can be ticked all the
/// same. Paused ones open their form instead.
class _Resting extends ConsumerStatefulWidget {
  const _Resting({required this.habits, required this.today});
  final List<Habit> habits;
  final Day today;

  @override
  ConsumerState<_Resting> createState() => _RestingState();
}

class _RestingState extends ConsumerState<_Resting> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    final muted = Palette.of(context).muted;
    final n = widget.habits.length;
    return Panel(
      padding: const EdgeInsets.fromLTRB(18, 2, 14, 2),
      child: Column(
        children: [
          Semantics(
            expanded: _open,
            child: Press(
              label: '$n resting today',
              onTap: () => setState(() => _open = !_open),
              child: SizedBox(
                height: 52,
                child: Row(
                  children: [
                    Expanded(
                      child: Rolling(
                        '$n resting today',
                        value: n,
                        align: Alignment.centerLeft,
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                          color: muted,
                        ),
                      ),
                    ),
                    AnimatedRotation(
                      turns: _open ? .5 : 0,
                      duration: motion(context, Pace.move),
                      curve: Pace.glide,
                      child: LineIcon(Ico.down, size: 20, color: muted),
                    ),
                    const SizedBox(width: 9),
                  ],
                ),
              ),
            ),
          ),
          Reveal(
            child: !_open
                ? null
                : LiveColumn(
                    children: [
                      for (final habit in widget.habits)
                        habit.plan.isPaused
                            ? HabitLink(
                                key: ValueKey(habit.id),
                                habit: habit,
                                note: 'Paused',
                                onTap: () =>
                                    HabitForm.open(context, habit: habit),
                              )
                            : HabitTile(
                                key: ValueKey(habit.id),
                                habit: habit,
                                day: widget.today,
                                done: false,
                                resting: switch (habit.plan.nextAfter(
                                  widget.today,
                                )) {
                                  null => 'Rest day',
                                  final next when next == widget.today + 1 =>
                                    'Next tomorrow',
                                  final next =>
                                    'Next on ${weekdayNames[next.weekday - 1]}',
                                },
                                onChanged: () =>
                                    PerfectDayPage.celebrate(context, ref),
                                onEdit: () =>
                                    HabitForm.open(context, habit: habit),
                              ),
                    ],
                  ),
          ),
        ],
      ),
    );
  }
}

class _FirstHabit extends StatelessWidget {
  const _FirstHabit();

  @override
  Widget build(BuildContext context) => Panel(
    padding: const EdgeInsets.all(18),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Pick a first habit', style: display(20)),
        const SizedBox(height: 6),
        for (final (name, icon) in habitIdeas.take(3))
          Consumer(
            builder: (context, ref, _) => Press(
              label: 'Add $name',
              onTap: () =>
                  ref.read(habitsProvider.notifier).add(name: name, icon: icon),
              child: SizedBox(
                height: 56,
                child: Row(
                  children: [
                    LineIcon(habitIcon(icon), size: 25),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        name,
                        style: const TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    const LineIcon(Ico.plus, weight: 2.4),
                  ],
                ),
              ),
            ),
          ),
        const SizedBox(height: 8),
        BigButton('Write my own', onTap: () => HabitForm.open(context)),
      ],
    ),
  );
}
