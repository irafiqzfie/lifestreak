import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/clock.dart';
import '../../core/day.dart';
import '../../core/icons.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../habits/habit_form.dart';
import '../habits/habits_controller.dart';
import '../heatmap/ranges.dart';
import '../pro/pro_controller.dart';
import '../pro/pro_page.dart';
import '../settings/settings_controller.dart';
import '../streaks/week_page.dart';
import '../titles/titles.dart';
import 'attempts.dart';
import 'avatar.dart';
import 'challenge_friend_page.dart';
import 'friend.dart';
import 'friend_heat_page.dart';
import 'friends_controller.dart';
import 'together_page.dart';

/// My totals next to one friend's.
class ComparePage extends ConsumerStatefulWidget {
  const ComparePage(this.friend, {super.key});

  /// The friend's account.
  final String friend;

  static Future<void> open(BuildContext context, String friend) =>
      Navigator.of(context)
          .push(MaterialPageRoute<void>(builder: (_) => ComparePage(friend)));

  @override
  ConsumerState<ComparePage> createState() => _ComparePageState();
}

class _ComparePageState extends ConsumerState<ComparePage> with Attempts {
  /// Null compares today only.
  HeatRange? _range = HeatRange.week;
  bool _removing = false;

  @override
  Widget build(BuildContext context) {
    final friends = ref.watch(friendsProvider);
    final friend = friends.accepted
        .where((f) => f.id == widget.friend)
        .firstOrNull;
    if (friend == null) {
      return const SubPage(
        title: 'Friends',
        children: [
          SizedBox(height: 40),
          Muted('You’re not friends now.', size: 16, align: TextAlign.center),
        ],
      );
    }
    final p = Palette.of(context);
    final today = ref.watch(todayProvider);
    final name = friends.nameOf(friend);
    final mine = Totals.of(ref.watch(progressProvider), 'You');
    final theirs = friends.totals[friend.id];
    final worn = ref.watch(wornTitleProvider);
    final from = _range?.start(today) ?? today;
    final a = mine.score(from, today), b = theirs?.score(from, today) ?? 0;
    final year = HeatRange.year.start(today);

    Widget half(
      String name,
      Widget avatar,
      int score,
      Totals? totals,
      List<Color> ramp,
    ) => Expanded(
      child: MergeSemantics(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                avatar,
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      color: Palette.ink,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Rolling.number(
                score,
                style: display(52, height: 1, color: Palette.ink),
              ),
            ),
            const SizedBox(height: 14),
            _Weeks(
              totals: totals,
              today: today,
              ramp: ramp,
              sunday: ref.watch(
                settingsProvider.select((s) => s.weekStartsSunday),
              ),
            ),
          ],
        ),
      ),
    );

    TableRow row(String name, Widget left, Widget right) => TableRow(
      children: [
        for (final cell in [
          left,
          Text(name, textAlign: TextAlign.center),
          right,
        ])
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 9),
            child: Center(child: cell),
          ),
      ],
    );
    Widget title(String? text) => text == null || text.isEmpty
        ? const Muted('None yet')
        : Text(
            text,
            textAlign: TextAlign.center,
            style: const TextStyle(fontWeight: FontWeight.w700),
          );
    Widget number(int n) => Text('$n', style: display(26, height: 1));

    return SubPage(
      title: 'You and $name',
      children: [
        Choices<HeatRange?>(
          fit: true,
          options: const {
            null: 'Day',
            HeatRange.week: 'Week',
            HeatRange.month: 'Month',
            HeatRange.quarter: 'Quarter',
            HeatRange.year: 'Year',
          },
          value: _range,
          onPick: (range) => setState(() => _range = range),
        ),
        const SizedBox(height: 16),
        // Heatmaps sit on white in both looks.
        Panel(
          color: Colors.white,
          child: Column(
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  half(
                    'You',
                    Avatar(friends.profile?.name ?? 'You'),
                    a,
                    mine,
                    greenRamp,
                  ),
                  const SizedBox(width: 22),
                  half(name, Avatar(name, id: friend.id), b, theirs, blueRamp),
                ],
              ),
              const SizedBox(height: 20),
              if (a + b > 0) ...[
                // Both start in the middle, and the leader pushes ahead.
                TweenAnimationBuilder<double>(
                  tween: Tween(begin: .5, end: a / (a + b)),
                  duration: motion(context, Pace.grow),
                  curve: Pace.glide,
                  builder: (context, share, _) => Row(
                    children: [
                      for (final (i, n) in [
                        (share * 1000).round(),
                        1000 - (share * 1000).round(),
                      ].indexed)
                        if (n > 0)
                          Expanded(
                            flex: n,
                            child: Container(
                              height: 18,
                              margin: EdgeInsets.only(
                                left: i == 1 && share > 0 ? 4 : 0,
                              ),
                              decoration: BoxDecoration(
                                color: i == 0 ? Palette.green : friendBlue,
                                borderRadius: BorderRadius.circular(9),
                              ),
                            ),
                          ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
              ],
              Semantics(
                container: true,
                liveRegion: true,
                child: Text(
                  theirs == null
                      ? '$name hasn’t shared any days yet'
                      : a == b
                      ? 'It’s a tie'
                      : a > b
                      ? 'You’re ${a - b} ahead'
                      : '$name is ${b - a} ahead',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                    color: Palette.ink,
                  ),
                ),
              ),
            ],
          ),
        ),
        if (theirs != null)
          BigButton(
            'See every day',
            quiet: true,
            onTap: () => FriendHeatPage.open(context, friend.id),
          )
        else
          const SizedBox(height: 14),
        Table(
          defaultVerticalAlignment: TableCellVerticalAlignment.middle,
          columnWidths: const {1: FlexColumnWidth(1.5)},
          children: [
            row(
              'Day streak',
              number(mine.streakOn(today)),
              number(theirs?.streakOn(today) ?? 0),
            ),
            row(
              'Perfect days this year',
              number(mine.perfectDays(year, today)),
              number(theirs?.perfectDays(year, today) ?? 0),
            ),
            row('Badges', _Badges(mine.best), _Badges(theirs?.best ?? 0)),
            if (worn != null || (theirs?.title ?? '').isNotEmpty)
              row('Title', title(worn?.title), title(theirs?.title)),
          ],
        ),
        const SizedBox(height: 14),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            LineIcon(Ico.lock, size: 17, color: p.muted),
            const SizedBox(width: 8),
            const Flexible(child: Muted('Habit names stay private')),
          ],
        ),
        const SizedBox(height: 18),
        ChallengeWithFriend(
          friend,
          gate: (action) =>
              ref.read(canAddFriendProvider) ? action() : ProPage.open(context),
        ),
        const SizedBox(height: 18),
        if (friends.mine.any((habit) => habit.pair == friend.pair))
          BigButton(
            'Open shared habits',
            onTap: () => TogetherPage.open(context, friend.id),
          )
        else
          BigButton(
            'Share a habit with $name',
            onTap: () => HabitForm.open(context, friend: friend),
          ),
        AskFirst(
          asking: _removing,
          button: BigButton(
            'Remove friend',
            quiet: true,
            onTap: () => setState(() => _removing = true),
          ),
          question: Padding(
            padding: const EdgeInsets.only(top: 14),
            child: Panel(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text('Remove $name?', style: display(18)),
                  const SizedBox(height: 4),
                  const Muted(
                    'You’ll stop seeing each other’s totals. Habits you share '
                    'stay with both of you, each with your own copy. Your '
                    'friend code changes too.',
                    size: 15,
                  ),
                  noteLine(),
                  const SizedBox(height: 14),
                  BigButton(
                    busy ? 'One moment' : 'Remove',
                    color: Palette.danger,
                    onTap: busy
                        ? null
                        : () => attempt(() async {
                            Feel.remove();
                            await ref
                                .read(friendsProvider.notifier)
                                .remove(friend);
                            if (context.mounted) Navigator.of(context).pop();
                            return null;
                          }),
                  ),
                  BigButton(
                    'Stay friends',
                    quiet: true,
                    onTap: () => setState(() => _removing = false),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _Badges extends StatelessWidget {
  const _Badges(this.best);
  final int best;

  @override
  Widget build(BuildContext context) {
    final earned = streakBadges.where((badge) => best >= badge.$2);
    if (earned.isEmpty) return const Muted('None yet');
    return Wrap(
      spacing: 4,
      runSpacing: 4,
      alignment: WrapAlignment.center,
      children: [
        for (final (name, goal, colour) in earned)
          Semantics(
            label: name,
            excludeSemantics: true,
            child: Container(
              width: 34,
              height: 34,
              alignment: Alignment.center,
              decoration: BoxDecoration(color: colour, shape: BoxShape.circle),
              child: Text(
                '$goal',
                textScaler: TextScaler.noScaling,
                style: display(
                  goal < 100 ? 14 : 12,
                  height: 1,
                  color: Palette.ink,
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// The last 13 weeks, small.
class _Weeks extends StatelessWidget {
  const _Weeks({
    required this.totals,
    required this.today,
    required this.ramp,
    required this.sunday,
  });
  final Totals? totals;
  final Day today;
  final List<Color> ramp;
  final bool sunday;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: AspectRatio(
      aspectRatio: 13 / 7,
      child: CustomPaint(painter: _WeeksPainter(this)),
    ),
  );
}

class _WeeksPainter extends CustomPainter {
  const _WeeksPainter(this.of);
  final _Weeks of;

  @override
  void paint(Canvas canvas, Size size) {
    final pitch = size.width / 13, paint = Paint();
    final first = of.today.startOfWeek(sunday: of.sunday) - 12 * 7;
    for (var i = 0; i < 13 * 7; i++) {
      final day = first + i;
      if (day > of.today) return;
      paint.color =
          of.ramp[shadeFor(
            of.totals?.doneOn(day) ?? 0,
            of.totals?.totalOn(day) ?? 0,
          )];
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(i ~/ 7 * pitch, i % 7 * pitch, pitch - 2, pitch - 2),
          const Radius.circular(3),
        ),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_WeeksPainter old) =>
      old.of.totals != of.totals || old.of.today != of.today;
}
