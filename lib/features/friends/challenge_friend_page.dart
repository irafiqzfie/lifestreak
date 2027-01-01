import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/clock.dart';
import '../../core/icons.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../challenges/challenge_page.dart';
import '../habits/habits_controller.dart';
import 'attempts.dart';
import 'friend.dart';
import 'friend_challenge.dart';
import 'friends_controller.dart';

/// Picks a challenge and sends it to a friend.
class ChallengeFriendPage extends ConsumerStatefulWidget {
  const ChallengeFriendPage(this.friend, {super.key});
  final Friend friend;

  static Future<void> open(BuildContext context, Friend friend) => Navigator.of(
    context,
  ).push(MaterialPageRoute<void>(builder: (_) => ChallengeFriendPage(friend)));

  @override
  ConsumerState<ChallengeFriendPage> createState() =>
      _ChallengeFriendPageState();
}

class _ChallengeFriendPageState extends ConsumerState<ChallengeFriendPage>
    with Attempts {
  Contest _contest = Contest.done;
  int _length = 7;

  /// The number picked, or null to follow the suggestion.
  int? _target;

  @override
  Widget build(BuildContext context) {
    final friends = ref.watch(friendsProvider);
    final name = friends.nameOf(widget.friend);
    final today = ref.watch(todayProvider);
    final mine = ref.watch(progressProvider);
    final theirs = friends.totals[widget.friend.id];
    final from = today - _length, to = today - 1;
    final before = mine.score(from, to) + (theirs?.score(from, to) ?? 0);
    // Their fullest day of the last week, as I don't know their rest days.
    var each = 0;
    for (var day = to - 6; day <= to; day += 1) {
      each = math.max(each, theirs?.totalOn(day) ?? 0);
    }
    var most = _length * each;
    for (var day = today; day < today + _length; day += 1) {
      most += mine.plannedOn(day);
    }
    most = most.clamp(2 * _length, 1000 * _length);
    final half = (most * .5).ceil(), more = (before * 1.1).ceil();
    final target = (_target ?? (more > half ? more : half)).clamp(1, most);
    return SubPage(
      title: 'Challenge $name',
      children: [
        for (final contest in Contest.values)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: PickRow(
              on: contest == _contest,
              icon: switch (contest) {
                Contest.done => Ico.today,
                Contest.perfect => Ico.star,
                Contest.together => Ico.people,
              },
              title: contest.title,
              note: switch (contest) {
                Contest.done => 'Every tick is a point',
                Contest.perfect => 'Fair when one of you has more habits',
                Contest.together => 'You both win, or neither does',
              },
              onTap: () => setState(() => _contest = contest),
            ),
          ),
        const SizedBox(height: 10),
        Choices(
          options: {for (final n in FriendChallenge.lengths) n: '$n days'},
          value: _length,
          onPick: (n) => setState(() {
            _length = n;
            _target = null;
          }),
        ),
        Reveal(
          child: _contest != Contest.together
              ? null
              : Padding(
                  padding: const EdgeInsets.only(top: 14),
                  child: TargetPicker(
                    value: target,
                    most: most,
                    unit: 'habits done together',
                    note: 'In the last $_length days: $before',
                    onChanged: (n) => setState(() => _target = n),
                  ),
                ),
        ),
        noteLine(),
        const SizedBox(height: 24),
        BigButton(
          busy ? 'One moment' : 'Send to $name',
          onTap: busy
              ? null
              : () => attempt(() async {
                  await ref
                      .read(friendsProvider.notifier)
                      .challenge(
                        widget.friend,
                        contest: _contest,
                        length: _length,
                        target: _contest == Contest.together ? target : 0,
                      );
                  Feel.mark();
                  if (context.mounted) Navigator.of(context).pop();
                  return null;
                }),
        ),
        const SizedBox(height: 12),
        Muted(
          'It starts on the day $name says yes. Habit names stay private.',
          align: TextAlign.center,
        ),
      ],
    );
  }
}

/// How a challenge between a friend and me stands, or how it went.
class FriendChallengeCard extends ConsumerWidget {
  const FriendChallengeCard(
    this.friend,
    this.challenge, {
    super.key,
    this.onTap,
    this.below,
  });
  final Friend friend;
  final FriendChallenge challenge;
  final VoidCallback? onTap;

  /// Buttons that belong to it.
  final Widget? below;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final friends = ref.watch(friendsProvider);
    final today = ref.watch(todayProvider);
    final name = friends.nameOf(friend);
    final theirs = friends.totals[friend.id];
    final a = challenge.scoreOf(Totals.of(ref.watch(progressProvider), 'You'));
    final b = challenge.scoreOf(theirs);
    final together = challenge.contest == Contest.together;
    final most = together
        ? challenge.target
        : [a, b, 1].reduce((a, b) => a > b ? a : b);
    final over = challenge.isOver(today);
    // Their phone may not have sent its last days yet.
    final late = over && (theirs == null || theirs.to < challenge.last!);
    final left = over ? 0 : challenge.daysLeft(today);
    final when = over
        ? 'Finished ${challenge.last!.short}'
        : left == 1
        ? 'Last day'
        : '$left days left';
    final verdict = together
        ? a + b >= challenge.target
              ? 'You made it together'
              : over && !late
              ? 'So close: ${challenge.target - a - b} short'
              : '${challenge.target - a - b} to go'
        : a == b
        ? over && !late
              ? 'It’s a tie'
              : 'Neck and neck'
        : over && !late
        ? a > b
              ? 'You won by ${a - b}'
              : '$name won by ${b - a}'
        : a > b
        ? 'You’re ${a - b} ahead'
        : '$name is ${b - a} ahead';

    Widget row(String name, int score, Color colour) => Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 6),
                Meter(score / most, height: 14, colour: colour),
              ],
            ),
          ),
          SizedBox(
            width: 56,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerRight,
              child: Rolling.number(score, style: display(24)),
            ),
          ),
        ],
      ),
    );

    final content = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(challenge.title, style: display(18)),
        Muted(when),
        row('You', a, Palette.green),
        row(name, b, friendBlue),
        const SizedBox(height: 14),
        Text(
          verdict,
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
        ),
        if (late)
          Muted(
            '$name’s last days may still come in.',
            align: TextAlign.center,
          ),
      ],
    );
    return Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (onTap == null)
            MergeSemantics(child: content)
          else
            Press(
              label:
                  'Challenge with $name, ${challenge.title}. $when. '
                  'You $a, $name $b. $verdict',
              onTap: onTap,
              child: content,
            ),
          ?below,
        ],
      ),
    );
  }
}

/// On the page of one friend: their challenge with me, or the way to one.
class ChallengeWithFriend extends ConsumerStatefulWidget {
  const ChallengeWithFriend(this.friend, {super.key, required this.gate});
  final Friend friend;

  /// Runs its action, unless that needs Pro first.
  final void Function(VoidCallback action) gate;

  @override
  ConsumerState<ChallengeWithFriend> createState() =>
      _ChallengeWithFriendState();
}

class _ChallengeWithFriendState extends ConsumerState<ChallengeWithFriend>
    with Attempts {
  bool _ending = false;

  @override
  Widget build(BuildContext context) {
    final friends = ref.watch(friendsProvider);
    final notify = ref.read(friendsProvider.notifier);
    final friend = widget.friend, name = friends.nameOf(friend);
    final today = ref.watch(todayProvider);
    final challenge = friend.challenge;
    void act(Future<void> Function() action) => attempt(() async {
      await action();
      return null;
    });
    void start() =>
        widget.gate(() => ChallengeFriendPage.open(context, friend));

    final (String step, Widget child) = switch (challenge) {
      null => (
        'none',
        Panel(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 4),
          child: MoreRow(
            name: 'Challenge $name',
            note: 'Who does the most, or reach a goal together',
            onTap: start,
          ),
        ),
      ),
      final c when c.start == null => (
        'asked ${c.by}',
        Panel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(c.title, style: display(18)),
              Muted(
                c.by == friends.me
                    ? '${c.length} days, waiting for $name to say yes'
                    : '$name challenges you, for ${c.length} days',
              ),
              const SizedBox(height: 14),
              if (c.by == friends.me)
                SmallButton(
                  'Cancel',
                  quiet: true,
                  onTap: busy
                      ? null
                      : () => act(() => notify.dropChallenge(friend)),
                )
              else
                Row(
                  children: [
                    Expanded(
                      child: SmallButton(
                        'No thanks',
                        quiet: true,
                        onTap: busy
                            ? null
                            : () => act(() => notify.dropChallenge(friend)),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: SmallButton(
                        'You’re on',
                        onTap: busy
                            ? null
                            : () => widget.gate(
                                () => act(() => notify.takeChallenge(friend)),
                              ),
                      ),
                    ),
                  ],
                ),
            ],
          ),
        ),
      ),
      final c => (
        'on',
        FriendChallengeCard(
          friend,
          c,
          below: Padding(
            padding: const EdgeInsets.only(top: 14),
            child: c.isOver(today)
                ? SmallButton('New challenge', onTap: start)
                : AskFirst(
                    asking: _ending,
                    button: SmallButton(
                      'End it early',
                      quiet: true,
                      onTap: () => setState(() => _ending = true),
                    ),
                    question: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Muted(
                          'It ends for $name too, without a result.',
                          size: 15,
                          align: TextAlign.center,
                        ),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            Expanded(
                              child: SmallButton(
                                'Keep going',
                                quiet: true,
                                onTap: () => setState(() => _ending = false),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: SmallButton(
                                'End it',
                                onTap: busy
                                    ? null
                                    : () => act(() async {
                                        await notify.dropChallenge(friend);
                                        _ending = false;
                                      }),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
          ),
        ),
      ),
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Swap(id: step, child: child),
        noteLine(),
      ],
    );
  }
}
