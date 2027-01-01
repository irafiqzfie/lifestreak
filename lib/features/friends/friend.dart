import 'package:flutter/foundation.dart';

import '../../core/day.dart';
import '../../core/progress.dart';
import 'friend_challenge.dart';

/// The name friends see, and the code they need to ask.
typedef Profile = ({String name, String code});

/// One friend, or someone who asked or was asked.
@immutable
class Friend {
  const Friend({
    required this.id,
    required this.pair,
    required this.name,
    required this.accepted,
    required this.askedByMe,
    this.touched = '',
    this.snoozeFrom,
    this.snoozeTo,
    this.challenge,
  });

  /// Their account.
  final String id;

  /// What the two accounts share is kept under this name.
  final String pair;
  final String name;
  final bool accepted, askedByMe;

  /// Changes whenever something shared changes.
  final String touched;

  /// The last snooze they sent me, and the last one I sent them.
  final Snooze? snoozeFrom, snoozeTo;

  /// The challenge between us, also while it waits for a yes.
  final FriendChallenge? challenge;

  static String pairOf(String a, String b) =>
      a.compareTo(b) < 0 ? '${a}_$b' : '${b}_$a';

  Map<String, Object?> toJson() => {
    'id': id,
    'pair': pair,
    'name': name,
    'accepted': accepted,
    'asked_by_me': askedByMe,
  };

  /// Snoozes, challenges and changes are fetched again, so only the rest is
  /// kept.
  static Friend fromJson(Map<String, dynamic> json) => Friend(
    id: json['id'] as String,
    pair: json['pair'] as String,
    name: json['name'] as String,
    accepted: json['accepted'] as bool,
    askedByMe: json['asked_by_me'] as bool,
  );
}

/// A gentle reminder about one shared habit.
typedef Snooze = ({String habit, String day});

/// One person's tap on one day. The later one counts.
typedef Tick = ({bool done, String at});

/// A habit two friends do together. Either one's tick counts for both, unless
/// they chose to each tick their own.
@immutable
class SharedHabit {
  const SharedHabit({
    required this.id,
    required this.pair,
    required this.name,
    required this.icon,
    required this.madeBy,
    required this.joined,
    required this.changedAt,
    this.leftBy = '',
    this.switched = const [],
    this.ticks = const {},
  });

  final String id, pair, name, icon, madeBy, changedAt;

  /// The day each person started with it.
  final Map<String, Day> joined;

  /// Whoever left first. The other person keeps it as their own.
  final String leftBy;

  /// The days on which the way of counting changed, oldest first. A shared
  /// habit starts with one tick for both, and each of these days switches
  /// between that and everyone ticking their own. Earlier days keep counting
  /// as they did.
  final List<Day> switched;

  /// For each day, everyone's last tap.
  final Map<Day, Map<String, Tick>> ticks;

  bool doneBy(String person, Day day) => ticks[day]?[person]?.done ?? false;
  bool isDone(Day day) => ticks[day]?.values.any((tick) => tick.done) ?? false;

  /// Whether everyone ticks their own on [day].
  bool isApart(Day day) => switched.where((from) => from <= day).length.isOdd;

  /// Whether [day] counts as done for [person].
  bool countsFor(String person, Day day) =>
      isApart(day) ? doneBy(person, day) : isDone(day);

  /// Changes the way of counting from [today] on.
  SharedHabit switchedOn(Day today) => copyWith(
    // Back and forth on one day leaves at most two, and never none: saving
    // without any would leave the account's as they are.
    switched: switched.length > 1 && switched[switched.length - 2] == today
        ? switched.sublist(0, switched.length - 1)
        : [...switched, today],
  );

  /// The days that count for [person], who may have joined later.
  Set<Day> daysFor(String person) {
    final start = joined[person];
    return {
      if (start != null)
        for (final day in ticks.keys)
          if (start <= day && countsFor(person, day)) day,
    };
  }

  SharedHabit copyWith({
    String? name,
    String? icon,
    String? changedAt,
    String? leftBy,
    Map<String, Day>? joined,
    List<Day>? switched,
    Map<Day, Map<String, Tick>>? ticks,
  }) => SharedHabit(
    id: id,
    pair: pair,
    madeBy: madeBy,
    name: name ?? this.name,
    icon: icon ?? this.icon,
    changedAt: changedAt ?? this.changedAt,
    leftBy: leftBy ?? this.leftBy,
    joined: joined ?? this.joined,
    switched: switched ?? this.switched,
    ticks: ticks ?? this.ticks,
  );

  /// Takes in the account's version. The later edit and the later tap count.
  /// Who joined and who left first is for the account to say.
  SharedHabit merge(SharedHabit other) {
    final newer = other.changedAt.compareTo(changedAt) > 0 ? other : this;
    final days = {
      for (final MapEntry(:key, :value) in ticks.entries) key: {...value},
    };
    other.ticks.forEach((day, people) {
      final mine = days.putIfAbsent(day, () => {});
      people.forEach((person, tick) {
        final old = mine[person];
        if (old == null || tick.at.compareTo(old.at) > 0) mine[person] = tick;
      });
    });
    return copyWith(
      name: newer.name,
      icon: newer.icon,
      switched: newer.switched,
      changedAt: newer.changedAt,
      leftBy: other.leftBy.isEmpty ? leftBy : other.leftBy,
      joined: {...joined, ...other.joined},
      ticks: days,
    );
  }

  Map<String, Object?> toJson() => {
    'pair': pair,
    'habit': habitJson(),
    'years': [for (final year in _years) yearJson(year)],
  };

  /// Null for anything that isn't a complete shared habit.
  static SharedHabit? fromJson(
    String pair,
    Map<dynamic, dynamic> habit,
    Iterable<Map<dynamic, dynamic>> years,
  ) {
    if (habit case {
      'id': String id,
      'name': String name,
      'icon': String icon,
      'made_by': String madeBy,
      'joined': Map joined,
      'left_by': String leftBy,
      'changed_at': String changedAt,
    }) {
      final ticks = <Day, Map<String, Tick>>{};
      for (final year in years) {
        final days = year['days'];
        if (year['habit_id'] != id || days is! Map) continue;
        days.forEach((date, people) {
          final day = Day.tryParse('${year['year']}-$date');
          if (day == null || people is! Map) return;
          people.forEach((person, tick) {
            if (tick case {'done': bool done, 'at': String at}) {
              (ticks[day] ??= {})['$person'] = (done: done, at: at);
            }
          });
        });
      }
      return SharedHabit(
        id: id,
        pair: pair,
        name: name,
        icon: icon,
        madeBy: madeBy,
        leftBy: leftBy,
        changedAt: changedAt,
        joined: {
          for (final MapEntry(:key, :value) in joined.entries)
            if (Day.tryParse('$value') case final day?) '$key': day,
        },
        switched: switch (habit['switched']) {
          final List days => [for (final day in days) ?Day.tryParse('$day')],
          _ => const [],
        },
        ticks: ticks,
      );
    }
    return null;
  }

  Map<String, Object?> habitJson() => {
    'id': id,
    'name': name,
    'icon': icon,
    'made_by': madeBy,
    'joined': {
      for (final MapEntry(:key, :value) in joined.entries) key: value.key,
    },
    'left_by': leftBy,
    'changed_at': changedAt,
    // Left out until it's used, which earlier versions never do.
    if (switched.isNotEmpty) 'switched': [for (final day in switched) day.key],
  };

  Set<int> get _years => {for (final day in ticks.keys) day.year};

  /// A year of ticks, or only those on [only].
  Map<String, Object?> yearJson(int year, {Set<Day>? only}) => {
    'habit_id': id,
    'year': '$year',
    'days': {
      for (final MapEntry(key: day, value: people) in ticks.entries)
        if (day.year == year && (only == null || only.contains(day)))
          day.key.substring(5): {
            for (final MapEntry(:key, :value) in people.entries)
              key: {'done': value.done, 'at': value.at},
          },
    },
  };
}

/// What a friend may see: how many habits were done each day, and no names.
@immutable
class Totals implements DayCounts {
  const Totals({
    required this.name,
    required this.from,
    required this.done,
    required this.total,
    required this.streak,
    required this.best,
    required this.lastActive,
    this.title = '',
  });

  /// Covers this year, and at least the last 90 days.
  factory Totals.of(Progress progress, String name, {String title = ''}) {
    final today = progress.today;
    final year = Day.of(today.year, 1, 1), quarter = today - 97;
    final from = year < quarter ? year : quarter;
    return Totals(
      name: name,
      from: from,
      done: [for (var d = from; d <= today; d += 1) progress.doneOn(d)],
      total: [for (var d = from; d <= today; d += 1) progress.totalOn(d)],
      streak: progress.dayStreak,
      best: progress.bestDayStreak,
      lastActive: progress.lastKept,
      title: title,
    );
  }

  /// The title they go by is empty without one.
  final String name, title;
  final Day from;
  final List<int> done, total;
  final int streak, best;

  /// The last day something was done, or a rest day after it.
  final Day? lastActive;

  @override
  int doneOn(Day day) => _at(done, day);
  @override
  int totalOn(Day day) => _at(total, day);

  /// The last day these cover.
  Day get to => from + (done.length - 1);

  int _at(List<int> list, Day day) {
    final i = day.number - from.number;
    return i < 0 || i >= list.length ? 0 : list[i];
  }

  int score(Day from, Day to) {
    var sum = 0;
    for (var day = from; day <= to; day += 1) {
      sum += doneOn(day);
    }
    return sum;
  }

  int perfectDays(Day from, Day to) {
    var sum = 0;
    for (var day = from; day <= to; day += 1) {
      if (doneOn(day) > 0 && doneOn(day) >= totalOn(day)) sum++;
    }
    return sum;
  }

  /// These may be some days old, so a streak that ended since shows as ended.
  int streakOn(Day today) =>
      lastActive == null || lastActive! < today - 1 ? 0 : streak;

  Map<String, Object> toJson() => {
    'name': name,
    'from': from.key,
    'done': done,
    'total': total,
    'streak': streak,
    'best': best,
    'last_active': lastActive?.key ?? '',
    if (title.isNotEmpty) 'title': title,
  };

  static Totals? fromJson(Map<dynamic, dynamic> json) {
    if (json case {
      'name': String name,
      'from': String from,
      'done': List done,
      'total': List total,
      'streak': int streak,
      'best': int best,
      'last_active': String lastActive,
    }) {
      final first = Day.tryParse(from);
      if (first == null) return null;
      List<int> numbers(List<dynamic> list) => [
        for (final n in list) n is int && n > 0 ? n : 0,
      ];
      return Totals(
        name: name,
        from: first,
        done: numbers(done),
        total: numbers(total),
        streak: streak,
        best: best,
        lastActive: Day.tryParse(lastActive),
        title: json['title'] is String ? json['title'] as String : '',
      );
    }
    return null;
  }
}
