import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/icons.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../challenges/challenge.dart';
import '../challenges/challenge_page.dart';
import '../habits/habits_controller.dart';
import '../titles/titles.dart';
import '../titles/titles_page.dart';
import 'marks.dart';
import 'review_page.dart';
import 'round_page.dart';
import 'streak_end_page.dart';

/// Something to look back on, above the habits on Today. One at a time, and
/// it never gets in the way of a tick.
class MomentCard extends ConsumerWidget {
  const MomentCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final card = _card(context, ref);
    return Reveal(child: card);
  }

  Widget? _card(BuildContext context, WidgetRef ref) {
    final progress = ref.watch(progressProvider);
    final marks = ref.watch(marksProvider);
    final week = lastWeekStart(ref);
    if (progress.firstDay == null) return null;
    final today = progress.today;

    if (progress.endedStreak case (:final from, :final to)
        // Short or old ones, and those with a new streak on its way, just go.
        when to.number - from.number >= 2 &&
            today - 30 <= to &&
            progress.dayStreak < 3 &&
            (marks.closedStreak == null || marks.closedStreak! < to)) {
      return _Card(
        title: 'Your ${to.number - from.number + 1}-day streak ended',
        note: 'Take a moment to close it',
        onTap: () => StreakEndPage.open(context, from, to),
      );
    }
    if (marks.round case final round? when round.isOver(today)) {
      return _Card(
        title: 'You finished a ${round.length}-day round',
        note: 'See how it went',
        onTap: () => RoundPage.open(context),
      );
    }
    if (ref.watch(challengeStateProvider) case final state?
        when !state.isOpen) {
      return _Card(
        title: state.isReached
            ? 'You reached your goal'
            : 'Your challenge is over',
        note: '${state.title}. See how it went',
        onTap: () => ChallengePage.open(context),
      );
    }
    final score = progress.score(week, week + 6);
    if (score > 0 && (marks.reviewed == null || marks.reviewed! < week)) {
      return _Card(
        title: 'Your last week',
        note:
            '${count(score, 'habit')} done, '
            '${count(progress.perfectDays(week, week + 6), 'perfect day')}',
        onTap: () => ReviewPage.open(context, ref),
      );
    }
    final titles = ref.watch(newTitlesProvider);
    if (titles.isNotEmpty) {
      return _Card(
        title: titles.length == 1
            ? 'New title: ${titles.single.title}'
            : 'You earned ${titles.length} titles',
        note: titles.length == 1
            ? 'See what it took'
            : 'Pick the one you go by',
        onTap: () => TitlesPage.open(context, ref),
      );
    }
    return null;
  }
}

class _Card extends StatelessWidget {
  const _Card({required this.title, required this.note, required this.onTap});
  final String title, note;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 14),
    child: Press(
      label: '$title. $note',
      onTap: onTap,
      child: Panel(
        padding: const EdgeInsets.fromLTRB(18, 14, 14, 14),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: display(18)),
                  const SizedBox(height: 2),
                  Muted(note),
                ],
              ),
            ),
            const SizedBox(width: 10),
            LineIcon(Ico.go, size: 20, color: Palette.of(context).muted),
          ],
        ),
      ),
    ),
  );
}
