import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/icons.dart';
import '../../core/progress.dart';
import '../habits/habits_controller.dart';
import '../moments/marks.dart';

/// Names someone earns by what they keep doing. The first ones go with the
/// icons of habits. The names in code are saved, so they can't change.
enum LifeTitle {
  water('Water Keeper', Ico.drop, 30, icons: {'drop'}),
  reader('Reader', Ico.book, 30, icons: {'book'}),
  athlete(
    'Athlete',
    Ico.run,
    30,
    icons: {'run', 'weights', 'bike', 'swim', 'football'},
  ),
  calm('Calm Mind', Ico.leaf, 30, icons: {'leaf', 'yoga', 'breathe'}),
  writer('Writer', Ico.pen, 30, icons: {'pen'}),
  sleeper('Good Sleeper', Ico.moon, 30, icons: {'moon'}),
  walker('Walker', Ico.walk, 30, icons: {'walk'}),
  cook('Home Cook', Ico.pot, 30, icons: {'pot'}),
  early('Early Bird', Ico.sun, 30, icons: {'sun'}),
  health('Health Keeper', Ico.heart, 30, icons: {'heart'}),
  energy('Live Wire', Ico.flame, 30, icons: {'flame'}),
  allRounder('All-Rounder', Ico.star, 10),
  comeback('Comeback', Ico.sun, 7),
  steady('Steady One', Ico.today, 30),
  unstoppable('Unstoppable', Ico.flame, 100),
  challenger('Challenger', Ico.flag, 3),
  teamPlayer('Team Player', Ico.people, 30);

  const LifeTitle(this.title, this.picture, this.need, {this.icons = const {}});
  final String title;
  final Ico picture;

  /// How much it takes.
  final int need;

  /// The habit icons it goes with.
  final Set<String> icons;

  /// What it takes, with the habit's own name where there is one.
  String how(String? habit) => switch (this) {
    allRounder => '$need perfect days',
    comeback => 'A $need-day streak after a break',
    steady || unstoppable => 'A $need-day streak',
    challenger => 'Reach $need of your own challenges',
    teamPlayer => 'Do a shared habit on $need days',
    _ => '${habit ?? 'Done'}, $need times',
  };
}

@immutable
class TitleState {
  const TitleState(this.title, this.have, [this.habit]);
  final LifeTitle title;
  final int have;

  /// The habit that comes closest.
  final String? habit;

  bool get earned => have >= title.need;
  String get how => title.how(habit);
}

/// The longest streak that began after at least three days without any habit
/// done.
int longestComeback(Progress progress) {
  final first = progress.firstDay;
  if (first == null) return 0;
  var best = 0, run = 0, gap = 0;
  var before = false, back = false;
  for (var day = first; day <= progress.today; day += 1) {
    if (progress.isRest(day)) continue;
    if (progress.doneOn(day) == 0) {
      gap++;
      run = 0;
      continue;
    }
    if (run == 0) back = before && gap >= 3;
    before = true;
    gap = 0;
    run++;
    if (back && run > best) best = run;
  }
  return best;
}

/// Every title within reach, earned or not. Those of habits I don't have are
/// left out.
final titlesProvider = Provider<List<TitleState>>((ref) {
  final state = ref.watch(allHabitsProvider);
  final progress = ref.watch(progressProvider);
  final won = ref.watch(marksProvider.select((m) => m.challengesWon));
  final first = progress.firstDay;
  if (first == null) return const [];
  final today = progress.today;

  (int, String?) most(Iterable<(String, String)> habits) {
    var best = (0, null as String?);
    for (final (id, name) in habits) {
      final days = progress.habitDays(id, first, today);
      if (best.$2 == null || days > best.$1) best = (days, name);
    }
    return best;
  }

  return [
    for (final title in LifeTitle.values)
      ?switch (title) {
        LifeTitle.allRounder => TitleState(
          title,
          progress.perfectDays(first, today),
        ),
        LifeTitle.comeback => TitleState(title, longestComeback(progress)),
        LifeTitle.steady ||
        LifeTitle.unstoppable => TitleState(title, progress.bestDayStreak),
        LifeTitle.challenger => TitleState(title, won),
        LifeTitle.teamPlayer => switch (most([
          for (final h in state.habits)
            if (h.partner != null) (h.id, h.name),
        ])) {
          (_, null) => null,
          (final days, _) => TitleState(title, days),
        },
        _ => switch (most([
          for (final h in state.habits)
            if (title.icons.contains(h.icon)) (h.id, h.name),
        ])) {
          (_, null) => null,
          (final days, final name) => TitleState(title, days, name),
        },
      },
  ];
});

/// The title I chose to go by, as long as it's earned.
final wornTitleProvider = Provider<LifeTitle?>((ref) {
  final worn = ref.watch(marksProvider.select((m) => m.title));
  if (worn == null) return null;
  return ref
      .watch(titlesProvider)
      .where((t) => t.earned && t.title.name == worn)
      .firstOrNull
      ?.title;
});

/// Earned titles that haven't been looked at.
final newTitlesProvider = Provider<List<LifeTitle>>((ref) {
  final seen = ref.watch(marksProvider.select((m) => m.seenTitles));
  return [
    for (final state in ref.watch(titlesProvider))
      if (state.earned && !seen.contains(state.title.name)) state.title,
  ];
});
