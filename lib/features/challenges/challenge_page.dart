import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/day.dart';
import '../../core/icons.dart';
import '../../core/progress.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../habits/habit.dart';
import '../habits/habits_controller.dart';
import '../moments/marks.dart';
import 'challenge.dart';

/// Sets a challenge for myself, shows how it's going, or how it went.
class ChallengePage extends ConsumerStatefulWidget {
  const ChallengePage({super.key});

  static Future<void> open(BuildContext context) =>
      Navigator.of(context)
          .push(MaterialPageRoute<void>(builder: (_) => const ChallengePage()));

  @override
  ConsumerState<ChallengePage> createState() => _ChallengePageState();
}

class _ChallengePageState extends ConsumerState<ChallengePage> {
  Goal _goal = Goal.done;
  int _length = 14;
  String? _habit;

  /// The number picked, or null to follow the suggestion.
  int? _target;

  @override
  Widget build(BuildContext context) {
    final progress = ref.watch(progressProvider);
    final state = ref.watch(challengeStateProvider);
    if (state != null) return _shown(state, progress.today);
    final habits = ref.watch(allHabitsProvider).habits;
    if (habits.isEmpty) {
      return const SubPage(
        title: 'Challenge',
        children: [
          SizedBox(height: 40),
          Muted(
            'Add a habit first, then challenge yourself with it.',
            size: 16,
            align: TextAlign.center,
          ),
        ],
      );
    }
    return _new(progress, habits);
  }

  Widget _shown(ChallengeState state, Day today) {
    final (:challenge, :title, :done, :isReached, :isOpen) = state;
    final marks = ref.read(marksProvider.notifier);
    void close() => Navigator.of(context).pop();
    final left = challenge.daysLeft(today);
    return SubPage(
      title: isOpen
          ? 'Challenge'
          : isReached
          ? 'You did it'
          : 'Time’s up',
      children: [
        const SizedBox(height: 8),
        Center(
          child: SizedBox.square(
            dimension: 208,
            child: Stack(
              fit: StackFit.expand,
              children: [
                Padding(
                  padding: const EdgeInsets.all(9),
                  child: Grow(
                    to: (done / challenge.target).clamp(0, 1),
                    builder: (context, value) => CircularProgressIndicator(
                      value: value,
                      strokeWidth: 18,
                      strokeCap: StrokeCap.round,
                      color: Palette.green,
                      backgroundColor: Palette.of(context).idle,
                    ),
                  ),
                ),
                Center(
                  child: MergeSemantics(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          '$done',
                          textScaler: TextScaler.noScaling,
                          style: display(64, height: 1),
                        ),
                        Text(
                          'of ${challenge.target}',
                          textScaler: TextScaler.noScaling,
                          style: TextStyle(
                            fontSize: 17,
                            color: Palette.of(context).muted,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 22),
        Text(title, textAlign: TextAlign.center, style: display(24)),
        const SizedBox(height: 4),
        Muted(
          isOpen
              ? '${left == 1 ? 'Last day' : '$left days left'}, until '
                    '${challenge.last.long}'
              : isReached
              ? 'You set yourself a goal and reached it.'
              : 'You got ${percentOf(done, challenge.target)} of the way. '
                    'That still counts.',
          size: 16,
          align: TextAlign.center,
        ),
        const SizedBox(height: 28),
        if (isOpen) ...[
          BigButton('Keep going', onTap: close),
          BigButton(
            'End this challenge',
            quiet: true,
            onTap: () {
              marks.endChallenge();
              close();
            },
          ),
        ] else ...[
          BigButton(
            'Set a new challenge',
            onTap: () => marks.endChallenge(won: isReached),
          ),
          BigButton(
            'Not now',
            quiet: true,
            onTap: () {
              marks.endChallenge(won: isReached);
              close();
            },
          ),
        ],
      ],
    );
  }

  Widget _new(Progress progress, List<Habit> habits) {
    final won = ref.watch(marksProvider).challengesWon;
    final today = progress.today;
    final habit =
        habits.where((h) => h.id == _habit).firstOrNull ?? habits.first;
    final id = _goal == Goal.habit ? habit.id : '';
    final most = Challenge.most(progress, _goal, id, _length);
    final target = (_target ?? Challenge.suggest(progress, _goal, id, _length))
        .clamp(1, most);
    final before = Challenge.countIn(
      progress,
      _goal,
      id,
      today - _length,
      today - 1,
    );
    return SubPage(
      title: 'New challenge',
      children: [
        const Padding(
          padding: EdgeInsets.fromLTRB(4, 8, 4, 18),
          child: Text(
            'Pick a number to reach, and how long you have.',
            style: TextStyle(fontSize: 17),
          ),
        ),
        Choices(
          fit: true,
          options: const {
            Goal.done: 'Habits done',
            Goal.perfect: 'Perfect days',
            Goal.habit: 'One habit',
          },
          value: _goal,
          onPick: (goal) => setState(() {
            _goal = goal;
            _target = null;
          }),
        ),
        Reveal(
          child: _goal != Goal.habit
              ? null
              : Padding(
                  padding: const EdgeInsets.only(top: 14),
                  child: Column(
                    children: [
                      for (final h in habits)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: PickRow(
                            on: h.id == habit.id,
                            icon: habitIcon(h.icon),
                            title: h.name,
                            onTap: () => setState(() {
                              _habit = h.id;
                              _target = null;
                            }),
                          ),
                        ),
                    ],
                  ),
                ),
        ),
        const SizedBox(height: 14),
        Choices(
          options: {for (final n in Challenge.lengths) n: '$n days'},
          value: _length,
          onPick: (n) => setState(() {
            _length = n;
            _target = null;
          }),
        ),
        const SizedBox(height: 14),
        TargetPicker(
          value: target,
          most: most,
          unit: switch (_goal) {
            Goal.done => target == 1 ? 'habit done' : 'habits done',
            Goal.perfect => target == 1 ? 'perfect day' : 'perfect days',
            Goal.habit => target == 1 ? 'time' : 'times',
          },
          note: 'In the last $_length days: $before',
          onChanged: (n) => setState(() => _target = n),
        ),
        const SizedBox(height: 24),
        BigButton(
          'Start the challenge',
          onTap: () {
            Feel.mark();
            ref
                .read(marksProvider.notifier)
                .startChallenge(Challenge(today, _length, _goal, target, id));
            Navigator.of(context).pop();
          },
        ),
        if (won > 0) ...[
          const SizedBox(height: 12),
          Muted(
            'You’ve reached ${count(won, 'challenge')} so far',
            align: TextAlign.center,
          ),
        ],
      ],
    );
  }
}

/// "73%", and never 100% before the end.
String percentOf(int done, int target) =>
    '${(done * 100 ~/ target).clamp(0, done < target ? 99 : 100)}%';

/// One of several rows to choose from.
class PickRow extends StatelessWidget {
  const PickRow({
    super.key,
    required this.on,
    required this.title,
    required this.onTap,
    this.icon,
    this.note,
  });
  final bool on;
  final Ico? icon;
  final String title;
  final String? note;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Press(
    label: note == null ? title : '$title, $note',
    selected: on,
    onTap: () {
      if (!on) Feel.choose();
      onTap();
    },
    child: ChoiceEdge(
      on: on,
      radius: 26,
      minHeight: 60,
      padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 9),
      child: Row(
        children: [
          if (icon case final icon?) ...[
            LineIcon(icon, size: 25),
            const SizedBox(width: 12),
          ],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 17,
                    height: 1.25,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                if (note case final note?) Muted(note),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}

/// A number with a button on either side.
class TargetPicker extends StatelessWidget {
  const TargetPicker({
    super.key,
    required this.value,
    required this.most,
    required this.unit,
    required this.note,
    required this.onChanged,
  });
  final int value, most;
  final String unit, note;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    // Big numbers move in bigger steps, landing on whole ones.
    final step = most > 60 ? 5 : 1;
    Widget button(Ico icon, String label, int to) {
      final can = to != value;
      return Press(
        label: label,
        onTap: can
            ? () {
                Feel.choose();
                onChanged(to);
              }
            : null,
        child: Opacity(
          opacity: can ? 1 : .4,
          child: Container(
            width: 52,
            height: 52,
            alignment: Alignment.center,
            decoration: BoxDecoration(color: p.inset, shape: BoxShape.circle),
            child: LineIcon(icon, weight: 2.4),
          ),
        ),
      );
    }

    return Panel(
      child: Row(
        children: [
          button(
            Ico.minus,
            'Less',
            ((value - 1) ~/ step * step).clamp(1, most),
          ),
          Expanded(
            child: Semantics(
              container: true,
              liveRegion: true,
              child: Column(
                children: [
                  Rolling.number(value, style: display(48, height: 1.1)),
                  Text(
                    unit,
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 2),
                  Muted(note, align: TextAlign.center),
                ],
              ),
            ),
          ),
          button(Ico.plus, 'More', ((value ~/ step + 1) * step).clamp(1, most)),
        ],
      ),
    );
  }
}

/// The challenge going on, on Today. Nothing without one.
class ChallengeCard extends ConsumerWidget {
  const ChallengeCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(challengeStateProvider);
    if (state == null || !state.isOpen) return const Reveal(child: null);
    final (:challenge, :title, :done, isReached: _, isOpen: _) = state;
    final left = challenge.daysLeft(ref.watch(progressProvider).today);
    return Reveal(
      child: Padding(
        padding: const EdgeInsets.only(top: 14),
        child: Press(
          label:
              'Challenge, $title. $done so far, '
              '${left == 1 ? 'last day' : '$left days left'}',
          onTap: () => ChallengePage.open(context),
          child: Panel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(child: Text(title, style: display(18))),
                    const SizedBox(width: 10),
                    Muted(left == 1 ? 'Last day' : '$left days left'),
                  ],
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(child: Meter(done / challenge.target, height: 14)),
                    const SizedBox(width: 12),
                    Rolling(
                      '$done/${challenge.target}',
                      value: done,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
