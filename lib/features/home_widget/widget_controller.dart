import 'dart:convert';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_parsing/path_parsing.dart';

import '../../core/clock.dart';
import '../../core/day.dart';
import '../../core/icons.dart';
import '../../core/progress.dart';
import '../../core/theme.dart';
import '../friends/friends_controller.dart';
import '../habits/habits_controller.dart';
import '../settings/settings_controller.dart';
import 'widget_service.dart';

/// How many days before today the widget knows about: enough for the widest
/// heatmap, 20 weeks.
const _past = 140;

/// Everything the widgets need to draw themselves, also on the coming days
/// while the app stays closed. Read by `ios/LifestreakWidget/Shelf.swift`.
final widgetPictureProvider = Provider<String>((ref) {
  final Day today = ref.watch(todayProvider);
  final state = ref.watch(allHabitsProvider);
  final progress = ref.watch(progressProvider);
  final settings = ref.watch(settingsProvider);
  final friends = ref.watch(friendsProvider);
  List<int> ramp(Palette p) => [
    for (final colour
        in settings.colours == HeatColours.green ? p.greens : p.redToGreens)
      colour.toARGB32() & 0xFFFFFF,
  ];
  return jsonEncode({
    'day': today.number,
    'theme': settings.theme.name,
    'sunday': settings.weekStartsSunday,
    'ramp': ramp(Palette.light),
    'darkRamp': ramp(Palette.dark),
    // The streak up to yesterday. The widget adds today itself.
    'before': progress.dayStreak - (progress.doneOn(today) > 0 ? 1 : 0),
    'past': [
      for (var day = today - _past; day < today; day += 1)
        _shade(progress, day),
    ].join(),
    'habits': [
      for (final habit in state.habits)
        {
          'id': habit.id,
          'name': habit.name,
          'icon': _outline(habitIcon(habit.icon)),
          'done': state.isDone(habit.id, today),
          // The days it counts on, as in `HabitPlan`.
          'days': habit.plan.isPaused ? 0 : habit.plan.days,
          // A friend's tick can't be taken back without asking, which only
          // the app can do.
          'friends': switch (friends.shared[habit.id]) {
            final shared? when !shared.isApart(today) =>
              shared.ticks[today]?.entries.any(
                    (tick) => tick.key != friends.me && tick.value.done,
                  ) ??
                  false,
            _ => false,
          },
        },
    ],
  });
});

/// One character for each day: its shade, or a dot before the first habit
/// and on rest days.
String _shade(Progress progress, Day day) {
  final total = progress.totalOn(day);
  return total == 0 ? '.' : '${shadeFor(progress.doneOn(day), total)}';
}

final _outlines = <Ico, String>{};

/// The icon's line in only four kinds of steps, which are simple to draw.
String _outline(Ico icon) => _outlines.putIfAbsent(icon, () {
  final steps = _Steps();
  writeSvgPathDataToPath(icon.data, steps);
  return steps.all.join(' ');
});

class _Steps extends PathProxy {
  final all = <String>[];
  void _add(String step, List<double> to) =>
      all.addAll([step, for (final n in to) n.toStringAsFixed(2)]);

  @override
  void moveTo(double x, double y) => _add('M', [x, y]);
  @override
  void lineTo(double x, double y) => _add('L', [x, y]);
  @override
  void cubicTo(double a, double b, double c, double d, double e, double f) =>
      _add('C', [a, b, c, d, e, f]);
  @override
  void close() => _add('Z', const []);
}

/// Keeps the widgets up to date, and takes in what was ticked on them when
/// the app opens.
final widgetUpdaterProvider = Provider<void>((ref) {
  final service = ref.watch(widgetServiceProvider);
  if (service == null) return;

  String? shown;
  Future<void> update() async {
    final taps = await service.taps();
    if (!ref.mounted) return;
    for (final MapEntry(:key, value: done) in taps.entries) {
      await _apply(ref, key, done);
      if (!ref.mounted) return;
    }
    final picture = ref.read(widgetPictureProvider);
    if (picture == shown && taps.isEmpty) return;
    await service.show(picture, taps);
    shown = picture;
  }

  var last = Future<void>.value();
  void updateSoon() => last = last
      .then((_) => ref.mounted ? update() : null)
      .catchError((Object error) {
        debugPrint('The widget could not be updated: $error');
      });

  final lifecycle = AppLifecycleListener(onResume: updateSoon);
  ref.onDispose(lifecycle.dispose);
  ref.listen(
    widgetPictureProvider,
    (_, _) => updateSoon(),
    fireImmediately: true,
  );
});

/// Does what a tap on the widget asked for, unless it is so already.
Future<void> _apply(Ref ref, String tap, bool done) async {
  final split = tap.indexOf('|');
  final number = split < 0 ? null : int.tryParse(tap.substring(0, split));
  if (number == null) return;
  final day = Day(number), id = tap.substring(split + 1);
  final habit = ref
      .read(allHabitsProvider)
      .habits
      .where((habit) => habit.id == id)
      .firstOrNull;
  // Deleted on another device in the meantime.
  if (habit == null) return;
  if (habit.partner == null) {
    if (ref.read(habitsProvider).isDone(id, day) != done) {
      await ref.read(habitsProvider.notifier).toggle(id, day);
    }
    return;
  }
  final state = ref.read(friendsProvider);
  final friends = ref.read(friendsProvider.notifier);
  if (state.shared[id]!.doneBy(state.me!, day) == done) return;
  if (!done && friends.needsAsking(id, day)) return;
  await friends.toggle(id, day);
}
