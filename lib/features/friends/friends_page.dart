import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/clock.dart';
import '../../core/icons.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../account/account_service.dart';
import '../account/sign_in_page.dart';
import '../habits/habits_controller.dart';
import '../habits/today_page.dart';
import '../home/home_shell.dart';
import '../pro/pro_controller.dart';
import '../pro/pro_page.dart';
import 'add_friend_page.dart';
import 'attempts.dart';
import 'avatar.dart';
import 'challenge_friend_page.dart';
import 'compare_page.dart';
import 'friend.dart';
import 'friends_controller.dart';
import 'friends_remote.dart';
import 'together_page.dart';

/// This week next to my friends, requests, and the habits we share.
class FriendsPage extends ConsumerStatefulWidget {
  const FriendsPage({super.key});

  @override
  ConsumerState<FriendsPage> createState() => _FriendsPageState();
}

class _FriendsPageState extends ConsumerState<FriendsPage> with Attempts {
  @override
  void initState() {
    super.initState();
    // Each visit fetches the latest totals.
    Future.microtask(() {
      if (mounted) ref.read(friendsProvider.notifier).refresh();
    });
  }

  @override
  Widget build(BuildContext context) {
    final friends = ref.watch(friendsProvider);
    final (title, over, body) = _content(friends);
    return RefreshIndicator(
      color: Palette.green,
      onRefresh: ref.read(friendsProvider.notifier).refresh,
      child: MainPageList(
        children: [
          PageHead(over: over, title: title, trailing: const SettingsButton()),
          const SizedBox(height: 16),
          ...body,
        ],
      ),
    );
  }

  (String title, String over, List<Widget>) _content(FriendsState friends) {
    const title = 'Friends', over = 'Better together';
    if (friends.friends.isEmpty && !ref.watch(canAddFriendProvider)) {
      return (
        title,
        over,
        [
          _Start(
            title: 'See how friends are doing',
            text:
                'Compare your week, or share a habit that counts for both of '
                'you. Friends come with Lifestreak Pro.',
            button: 'See Pro',
            onTap: () => ProPage.open(context),
          ),
        ],
      );
    }
    if (!friends.active) {
      final other = ref.watch(accountProvider) != null;
      final possible =
          ref.watch(friendsRemoteProvider) != null &&
          ref.watch(accountServiceProvider) != null;
      return (
        title,
        over,
        [
          _Start(
            title: 'See how friends are doing',
            text: other
                ? 'The habits on this device belong to another account. '
                      'Choose which to use in Settings first.'
                : possible
                ? 'Compare your week, or share a habit that counts for both '
                      'of you. You need an account, so friends can find you.'
                : 'Friends need an account, and accounts aren’t available '
                      'here right now.',
            button: other || !possible ? null : 'Sign in or create one',
            onTap: () => SignInPage.open(context),
          ),
        ],
      );
    }
    if (friends.profile == null) {
      return (
        title,
        over,
        [
          if (friends.loaded)
            const NameForm()
          else if (friends.offline)
            _Start(
              title: 'Your friends couldn’t be reached',
              text: 'You seem to be offline.',
              button: 'Try again',
              onTap: ref.read(friendsProvider.notifier).refresh,
            )
          else
            const Center(child: Muted('Getting your friends', size: 15)),
        ],
      );
    }
    final today = ref.watch(todayProvider);
    final progress = ref.watch(progressProvider);
    int week(Friend friend) =>
        friends.totals[friend.id]?.score(today - 6, today) ?? 0;
    final accepted = friends.accepted.toList()
      ..sort((a, b) => week(b).compareTo(week(a)));
    final mine = progress.weekScore;
    final best = accepted.isEmpty ? 0 : week(accepted.first);
    final most = [mine, best, 1].reduce((a, b) => a > b ? a : b);
    final notify = ref.read(friendsProvider.notifier);
    return (
      accepted.isEmpty
          ? title
          : mine == best
          ? 'It’s a tie'
          : mine > best
          ? 'You’re in the lead'
          : '${friends.nameOf(accepted.first)} leads',
      accepted.isEmpty ? over : 'This week',
      [
        if (friends.offline)
          const Padding(
            padding: EdgeInsets.only(bottom: 14),
            child: Muted(
              'You’re offline, so this may be out of date.',
              align: TextAlign.center,
            ),
          ),
        LiveColumn(
          children: [
            for (final friend in friends.asking)
              _Question(
                key: ValueKey(friend.pair),
                avatar: Avatar(friend.name, id: friend.id),
                title: '${friend.name} wants to be friends',
                text:
                    'You’d see each other’s daily totals and streaks, never the '
                    'names of your habits.',
                yes: 'Accept',
                onYes: busy
                    ? null
                    : () => _needsPro(() => notify.accept(friend)),
                onNo: busy ? null : () => _do(() => notify.remove(friend)),
              ),
            for (final habit in friends.offered)
              if (friends.friendOf(habit) case final friend?)
                _Question(
                  key: ValueKey(habit.id),
                  avatar: Avatar(friends.nameOf(friend), id: friend.id),
                  title:
                      '${friends.nameOf(friend)} wants to share ${habit.name}',
                  text: habit.isApart(today)
                      ? 'It joins your list, and you each tick your own.'
                      : 'It joins your list, and counts for you both.',
                  yes: 'Join',
                  onYes: () => _needsPro(() => notify.join(habit.id)),
                  onNo: () => notify.leave(habit.id),
                ),
            for (final friend in friends.challenging)
              if (friend.challenge case final challenge?)
                _Question(
                  key: ValueKey('challenge ${friend.pair}'),
                  avatar: Avatar(friends.nameOf(friend), id: friend.id),
                  title: '${friends.nameOf(friend)} challenges you',
                  text: '${challenge.title}, for ${challenge.length} days.',
                  yes: 'You’re on',
                  onYes: busy
                      ? null
                      : () => _needsPro(() => notify.takeChallenge(friend)),
                  onNo: busy
                      ? null
                      : () => _do(() => notify.dropChallenge(friend)),
                ),
          ],
        ),
        noteLine(),
        if (accepted.isEmpty)
          _Start(
            title: 'Bring a friend',
            text:
                'Compare your week, or share a habit that counts for both of '
                'you. You’ll swap a short code to find each other.',
            button: 'Add a friend',
            onTap: _add,
          )
        else ...[
          _Lane(
            name: 'You',
            avatar: Avatar(friends.profile!.name),
            score: mine,
            share: mine / most,
            live: true,
          ),
          for (final friend in accepted)
            _Lane(
              name: friends.nameOf(friend),
              avatar: Avatar(friends.nameOf(friend), id: friend.id),
              score: week(friend),
              share: week(friend) / most,
              onTap: () => ComparePage.open(context, friend.id),
            ),
        ],
        for (final friend in accepted)
          if (friend.challenge case final challenge?
              when challenge.isRecent(today))
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: FriendChallengeCard(
                friend,
                challenge,
                onTap: () => ComparePage.open(context, friend.id),
              ),
            ),
        LiveColumn(
          children: [
            for (final friend in friends.friends)
              if (!friend.accepted && friend.askedByMe)
                Padding(
                  key: ValueKey(friend.pair),
                  padding: const EdgeInsets.fromLTRB(4, 10, 0, 0),
                  child: Row(
                    children: [
                      Expanded(
                        child: Muted(
                          'Waiting for ${friend.name} to say yes',
                          size: 15,
                        ),
                      ),
                      SmallButton(
                        'Cancel',
                        quiet: true,
                        onTap: busy
                            ? null
                            : () => _do(() => notify.remove(friend)),
                      ),
                    ],
                  ),
                ),
          ],
        ),
        for (final friend in accepted)
          if (friends.mine.any((habit) => habit.pair == friend.pair))
            Padding(
              padding: const EdgeInsets.only(top: 18),
              child: _SharedCard(friend: friend),
            ),
        if (accepted.isNotEmpty) ...[
          const SizedBox(height: 10),
          BigButton('Add a friend', quiet: true, onTap: _add),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              LineIcon(Ico.lock, size: 17, color: Palette.of(context).muted),
              const SizedBox(width: 8),
              const Flexible(
                child: Muted('Friends only see totals and shared habits'),
              ),
            ],
          ),
        ],
      ],
    );
  }

  void _add() => _needsPro(() async => AddFriendPage.open(context));

  void _needsPro(Future<void> Function() action) =>
      ref.read(canAddFriendProvider) ? _do(action) : ProPage.open(context);

  void _do(Future<void> Function() action) => attempt(() async {
    await action();
    return null;
  });
}

/// A card that explains what comes next.
class _Start extends StatelessWidget {
  const _Start({
    required this.title,
    required this.text,
    required this.button,
    required this.onTap,
  });
  final String title, text;
  final String? button;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Panel(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(title, style: display(20)),
        const SizedBox(height: 6),
        Text(text),
        if (button case final button?) ...[
          const SizedBox(height: 18),
          BigButton(button, onTap: onTap),
        ],
      ],
    ),
  );
}

/// A friend's question, with a yes and a no.
class _Question extends StatelessWidget {
  const _Question({
    super.key,
    required this.avatar,
    required this.title,
    required this.text,
    required this.yes,
    required this.onYes,
    required this.onNo,
  });
  final Widget avatar;
  final String title, text, yes;
  final VoidCallback? onYes, onNo;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 14),
    child: Panel(
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          Row(
            children: [
              avatar,
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: display(17)),
                    const SizedBox(height: 2),
                    Muted(text),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: SmallButton('No thanks', quiet: true, onTap: onNo),
              ),
              const SizedBox(width: 8),
              Expanded(child: SmallButton(yes, onTap: onYes)),
            ],
          ),
        ],
      ),
    ),
  );
}

/// One person's week as a bar.
class _Lane extends StatelessWidget {
  const _Lane({
    required this.name,
    required this.avatar,
    required this.score,
    required this.share,
    this.live = false,
    this.onTap,
  });
  final String name;
  final Widget avatar;
  final int score;
  final double share;
  final bool live;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final row = Row(
      children: [
        Expanded(
          child: LayoutBuilder(
            builder: (context, box) => Align(
              alignment: Alignment.centerLeft,
              child: Grow(
                to: share,
                builder: (context, share) => Container(
                  // Wide enough for the name, whatever the score.
                  width: (box.maxWidth * (.46 + .54 * share)),
                  height: 56,
                  padding: const EdgeInsets.fromLTRB(18, 4, 4, 4),
                  decoration: BoxDecoration(
                    color: live ? Palette.green : Palette.of(context).surface,
                    borderRadius: BorderRadius.circular(28),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            color: live ? Palette.ink : null,
                          ),
                        ),
                      ),
                      avatar,
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
        SizedBox(
          width: 52,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerRight,
            child: Rolling.number(score, style: display(24)),
          ),
        ),
      ],
    );
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: onTap == null
          ? MergeSemantics(child: row)
          : Press(
              label: '$name, ${count(score, 'point')}. Compare',
              onTap: onTap,
              child: row,
            ),
    );
  }
}

/// How many days in a row a friend and I did something together. Where we each
/// tick our own, that takes both of us.
int daysTogether(FriendsState friends, Friend friend, WidgetRef ref) {
  final together = {
    for (final habit in friends.mine)
      if (habit.pair == friend.pair)
        habit.id: {
          for (final day in habit.daysFor(friends.me!))
            if (!habit.isApart(day) || habit.doneBy(friend.id, day)) day,
        },
  };
  final habits = ref
      .watch(allHabitsProvider)
      .habits
      .where((habit) => together.containsKey(habit.id))
      .toList();
  return HabitsState(
    habits: habits,
    logs: together,
  ).progress(ref.watch(todayProvider)).dayStreak;
}

class _SharedCard extends ConsumerWidget {
  const _SharedCard({required this.friend});
  final Friend friend;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final friends = ref.watch(friendsProvider);
    final today = ref.watch(todayProvider);
    final name = friends.nameOf(friend);
    final days = daysTogether(friends, friend, ref);
    return Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('You and $name', style: display(20)),
                    Muted(
                      days == 0
                          ? 'Start a streak together'
                          : '${count(days, 'day')} in a row',
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Duo(
                me: friends.profile?.name ?? 'You',
                friend: name,
                friendId: friend.id,
                size: 52,
                edge: Palette.of(context).surface,
              ),
            ],
          ),
          const SizedBox(height: 10),
          for (final habit in friends.mine)
            if (habit.pair == friend.pair)
              _SharedRow(
                habit,
                mine: habit.countsFor(friends.me!, today),
                // Only where it can differ from mine.
                friend: habit.isApart(today) ? friend : null,
                name: name,
                theirs: habit.countsFor(friend.id, today),
              ),
          const SizedBox(height: 12),
          SmallButton(
            'Open shared habits',
            quiet: true,
            onTap: () => TogetherPage.open(context, friend.id),
          ),
        ],
      ),
    );
  }
}

/// One shared habit today. Where we each tick our own, [friend] is given, and
/// their face is bright once they did it.
class _SharedRow extends StatelessWidget {
  const _SharedRow(
    this.habit, {
    required this.mine,
    required this.friend,
    required this.name,
    required this.theirs,
  });
  final SharedHabit habit;
  final bool mine, theirs;
  final Friend? friend;
  final String name;

  @override
  Widget build(BuildContext context) {
    String said(bool done) => done ? 'done' : 'not done';
    return Semantics(
      container: true,
      label: friend == null
          ? '${habit.name}, ${said(mine)} today'
          : '${habit.name} today. You: ${said(mine)}. '
                '$name: ${said(theirs)}',
      excludeSemantics: true,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 52),
        child: Row(
          children: [
            LineIcon(habitIcon(habit.icon), size: 23),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                habit.name,
                style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            if (friend case final friend?) ...[
              const SizedBox(width: 8),
              AnimatedOpacity(
                opacity: theirs ? 1 : .35,
                duration: motion(context, Pace.move),
                child: Avatar(name, id: friend.id, size: 34),
              ),
              const SizedBox(width: 8),
            ],
            TickCircle(done: mine, size: 34),
          ],
        ),
      ),
    );
  }
}
