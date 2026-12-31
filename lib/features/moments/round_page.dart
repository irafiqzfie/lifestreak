import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/day.dart';
import '../../core/progress.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../habits/habits_controller.dart';
import 'figures.dart';
import 'marks.dart';

/// Starts a round, shows the one going on, or looks back on a finished one.
class RoundPage extends ConsumerStatefulWidget {
  const RoundPage({super.key});

  static Future<void> open(BuildContext context) =>
      Navigator.of(context)
          .push(MaterialPageRoute<void>(builder: (_) => const RoundPage()));

  @override
  ConsumerState<RoundPage> createState() => _RoundPageState();
}

class _RoundPageState extends ConsumerState<RoundPage> {
  /// The length picked for the next round.
  int? _length;

  @override
  Widget build(BuildContext context) {
    final progress = ref.watch(progressProvider);
    final marks = ref.read(marksProvider.notifier);
    final round = ref.watch(marksProvider).round;
    final today = progress.today;
    final length = _length ?? round?.length ?? 7;
    void close() => Navigator.of(context).pop();

    if (round != null && !round.isOver(today)) {
      return SubPage(
        title: '${round.length}-day round',
        children: [
          Text(
            'Day ${round.dayNumber(today)}',
            textAlign: TextAlign.center,
            style: display(56, height: 1.1),
          ),
          Muted('Ends ${round.last.long}', size: 16, align: TextAlign.center),
          const SizedBox(height: 18),
          Panel(child: RoundDots(round, progress)),
          const SizedBox(height: 18),
          _figures(progress, round.start, today),
          const SizedBox(height: 24),
          BigButton('Keep going', onTap: close),
          BigButton(
            'End this round',
            quiet: true,
            onTap: () {
              marks.endRound();
              close();
            },
          ),
        ],
      );
    }

    return SubPage(
      title: round == null ? 'New round' : 'Round finished',
      children: [
        if (round == null)
          const Padding(
            padding: EdgeInsets.fromLTRB(4, 8, 4, 0),
            child: Text(
              'A round is a short stretch with an end. Tick something every '
              'day, look back when it’s over, then start again if you like.',
              style: TextStyle(fontSize: 17),
            ),
          )
        else ...[
          Text(
            '${progress.activeDays(round.start, round.last)} of ${round.length}',
            textAlign: TextAlign.center,
            style: display(56, height: 1.1),
          ),
          Muted(
            'days with a habit done, ${round.start.short} to '
            '${round.last.short}',
            size: 16,
            align: TextAlign.center,
          ),
          const SizedBox(height: 18),
          Panel(child: RoundDots(round, progress)),
          const SizedBox(height: 18),
          _figures(progress, round.start, round.last),
          const SectionTitle('Go again?'),
        ],
        const SizedBox(height: 18),
        Choices(
          options: {for (final n in Round.lengths) n: '$n days'},
          value: length,
          onPick: (n) => setState(() => _length = n),
        ),
        const SizedBox(height: 18),
        BigButton(
          'Start a $length-day round',
          onTap: () {
            Feel.mark();
            marks.startRound(today, length);
            close();
          },
        ),
        if (round != null)
          BigButton(
            'Not now',
            quiet: true,
            onTap: () {
              marks.endRound();
              close();
            },
          ),
      ],
    );
  }

  Widget _figures(Progress progress, Day from, Day to) => Figures({
    'habits done': progress.score(from, to),
    'perfect days': progress.perfectDays(from, to),
  });
}

/// The round going on, on Today. Nothing without one.
class RoundCard extends ConsumerWidget {
  const RoundCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final round = ref.watch(marksProvider).round;
    final progress = ref.watch(progressProvider);
    if (round == null ||
        round.isOver(progress.today) ||
        progress.firstDay == null) {
      return const Reveal(child: null);
    }
    final day = round.dayNumber(progress.today);
    return Reveal(
      child: Padding(
        padding: const EdgeInsets.only(top: 14),
        child: Press(
          label: 'Round, day $day of ${round.length}',
          onTap: () => RoundPage.open(context),
          child: Panel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        '${round.length}-day round',
                        style: display(18),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Muted(day == round.length ? 'Last day' : 'Day $day'),
                  ],
                ),
                const SizedBox(height: 14),
                RoundDots(round, progress),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// One dot for each day of a round.
class RoundDots extends StatelessWidget {
  const RoundDots(this.round, this.progress, {super.key});
  final Round round;
  final Progress progress;

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    final done = progress.activeDays(round.start, round.last);
    return Semantics(
      container: true,
      label: '${count(done, 'day')} with a habit done so far',
      child: GridView.count(
        crossAxisCount: round.length == 30 ? 10 : 7,
        mainAxisSpacing: 8,
        crossAxisSpacing: 8,
        shrinkWrap: true,
        padding: EdgeInsets.zero,
        // Seven big circles would crowd the page.
        childAspectRatio: round.length == 30 ? 1 : 1.4,
        physics: const NeverScrollableScrollPhysics(),
        children: [
          for (var day = round.start; day <= round.last; day += 1)
            AnimatedContainer(
              duration: motion(context, Pace.move),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: progress.isPerfect(day)
                    ? Palette.deepGreen
                    : progress.doneOn(day) > 0
                    ? Palette.green
                    : day < progress.today
                    ? p.idle
                    : null,
                border: progress.today <= day && progress.doneOn(day) == 0
                    ? Border.all(
                        width: 2,
                        color: day == progress.today ? p.text : p.idle,
                      )
                    : null,
              ),
            ),
        ],
      ),
    );
  }
}
