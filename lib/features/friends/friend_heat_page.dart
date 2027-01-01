import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/clock.dart';
import '../../core/day.dart';
import '../../core/progress.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../habits/habits_controller.dart';
import '../heatmap/heat_grid.dart';
import '../heatmap/ranges.dart';
import '../settings/settings_controller.dart';
import 'avatar.dart';
import 'friends_controller.dart';

/// A friend's whole heatmap, with mine to switch to. Totals only.
class FriendHeatPage extends ConsumerStatefulWidget {
  const FriendHeatPage(this.friend, {super.key});

  /// The friend's account.
  final String friend;

  static Future<void> open(BuildContext context, String friend) => Navigator.of(
    context,
  ).push(MaterialPageRoute<void>(builder: (_) => FriendHeatPage(friend)));

  @override
  ConsumerState<FriendHeatPage> createState() => _FriendHeatPageState();
}

class _FriendHeatPageState extends ConsumerState<FriendHeatPage> {
  HeatRange _range = HeatRange.days90;
  bool _mine = false;

  /// The chosen day, or null to follow today.
  Day? _picked;

  @override
  Widget build(BuildContext context) {
    final friends = ref.watch(friendsProvider);
    final friend = friends.accepted
        .where((f) => f.id == widget.friend)
        .firstOrNull;
    final theirs = friends.totals[widget.friend];
    if (friend == null || theirs == null) {
      return const SubPage(
        title: 'Heatmap',
        children: [
          SizedBox(height: 40),
          Muted(
            'There are no days to show now.',
            size: 16,
            align: TextAlign.center,
          ),
        ],
      );
    }
    final p = Palette.of(context);
    final today = ref.watch(todayProvider);
    final mine = ref.watch(progressProvider);
    final name = friends.nameOf(friend);
    final selected = _picked ?? today;
    String describe(DayCounts counts, Day day) => counts.totalOn(day) == 0
        ? 'No habits that day'
        : '${counts.doneOn(day)} of ${counts.totalOn(day)} habits';

    Widget person(String name, Widget avatar, DayCounts counts) =>
        MergeSemantics(
          child: Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Row(
              children: [
                avatar,
                const SizedBox(width: 12),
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
                      Muted(describe(counts, selected)),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );

    return SubPage(
      title: 'Every day',
      children: [
        Choices(
          options: {false: name, true: 'You'},
          value: _mine,
          onPick: (mine) => setState(() => _mine = mine),
        ),
        const SizedBox(height: 10),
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
        Panel(
          padding: const EdgeInsets.fromLTRB(16, 18, 16, 18),
          child: HeatBlocks(
            range: _range,
            today: today,
            counts: _mine ? mine : theirs,
            describe: (day) => describe(_mine ? mine : theirs, day),
            ramp: _mine ? p.greens : p.blues,
            selected: selected,
            sunday: ref.watch(
              settingsProvider.select((s) => s.weekStartsSunday),
            ),
            onPick: (day) =>
                setState(() => _picked = day == today ? null : day),
          ),
        ),
        const SizedBox(height: 18),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Semantics(
            container: true,
            liveRegion: true,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  selected == today ? 'Today' : selected.long,
                  style: display(18),
                ),
                person(name, Avatar(name, id: friend.id, size: 40), theirs),
                person(
                  'You',
                  Avatar(friends.profile?.name ?? 'You', size: 40),
                  mine,
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
