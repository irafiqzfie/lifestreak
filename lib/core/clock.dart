import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'day.dart';

final nowProvider = Provider<DateTime Function()>((ref) => DateTime.now);

/// Today's date. Moves on at midnight and when the app is reopened.
final todayProvider = NotifierProvider<TodayNotifier, Day>(TodayNotifier.new);

class TodayNotifier extends Notifier<Day> {
  Timer? _timer;

  @override
  Day build() {
    final lifecycle = AppLifecycleListener(onResume: refresh);
    ref.onDispose(() {
      lifecycle.dispose();
      _timer?.cancel();
    });
    final now = ref.watch(nowProvider)();
    _scheduleMidnight(now);
    return Day.from(now);
  }

  void refresh() {
    final now = ref.read(nowProvider)();
    state = Day.from(now);
    _scheduleMidnight(now);
  }

  void _scheduleMidnight(DateTime now) {
    _timer?.cancel();
    final midnight = DateTime(now.year, now.month, now.day + 1);
    _timer = Timer(
      midnight.difference(now) + const Duration(seconds: 1),
      refresh,
    );
  }
}
