import 'dart:convert';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lifestreak/core/clock.dart';
import 'package:lifestreak/core/day.dart';
import 'package:lifestreak/core/store.dart';
import 'package:lifestreak/features/habits/habits_controller.dart';
import 'package:lifestreak/features/home_widget/widget_controller.dart';
import 'package:lifestreak/features/home_widget/widget_service.dart';

final today = Day.of(2026, 12, 25);

/// Keeps taps until they are handled, as the iPhone's side does.
class FakeWidget implements WidgetService {
  final waiting = <String, bool>{};
  Map<String, dynamic> picture = {};
  int shows = 0;

  void tap(String id, bool done, [Day? day]) =>
      waiting['${(day ?? today).number}|$id'] = done;

  @override
  Future<Taps> taps() async => {...waiting};
  @override
  Future<void> show(String picture, Taps handled) async {
    shows++;
    this.picture = jsonDecode(picture) as Map<String, dynamic>;
    waiting.removeWhere((key, done) => handled[key] == done);
  }

  List<bool> get done => [
    for (final habit in picture['habits'] as List) habit['done'] as bool,
  ];
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late FakeWidget widget;
  late MemoryStore store;
  setUp(() {
    widget = FakeWidget();
    store = MemoryStore({
      'habit_list': '[{"id":"h_1","name":"Read","icon":"book"},{"id":"h_2","name":"Run"}]',
      'habit_log_h_1_2026-12-23': true,
      'habit_log_h_1_2026-12-24': true,
      'habit_log_h_2_2026-12-24': true,
    });
  });

  Future<ProviderContainer> open() async {
    final box = ProviderContainer(
      overrides: [
        storeProvider.overrideWithValue(store),
        widgetServiceProvider.overrideWithValue(widget),
        nowProvider.overrideWithValue(() => DateTime(2026, 12, 25, 9)),
      ],
    );
    addTearDown(box.dispose);
    box.listen(widgetUpdaterProvider, (_, _) {});
    await pumpEventQueue();
    return box;
  }

  test('the widget is given today, the past and the streak', () async {
    final box = await open();
    expect(widget.picture['day'], today.number);
    expect(widget.picture['before'], 2);
    expect(widget.picture['past'], hasLength(140));
    // Nothing before the first habit, then one of one and two of two.
    expect(widget.picture['past'], endsWith('.66'));
    expect(widget.done, [false, false]);
    expect(widget.picture['habits'][0]['icon'], startsWith('M '));

    await box.read(habitsProvider.notifier).toggle('h_1', today);
    await pumpEventQueue();
    expect(widget.done, [true, false]);
    expect(widget.picture['before'], 2);
  });

  test('the widget knows the days of each habit', () async {
    final day = today.weekday;
    await store.write(
      'marks',
      '{"plan:h_1":"1970-01-01:${127 - (1 << (day - 1))}",'
          '"plan:h_2":"2026-12-25:0"}',
    );
    await open();
    expect(widget.picture['habits'][0]['days'], 127 - 16);
    expect(widget.picture['habits'][1]['days'], 0);
  });

  test('taps on the widget count once the app opens', () async {
    widget
      ..tap('h_1', true)
      ..tap('h_2', true, today - 2)
      ..tap('gone', true);
    final box = await open();
    final habits = box.read(habitsProvider);
    expect(habits.isDone('h_1', today), isTrue);
    expect(habits.isDone('h_2', today - 2), isTrue);
    expect(store.read('habit_log_h_1_2026-12-25'), true);
    expect(widget.done, [true, false]);
    expect(widget.waiting, isEmpty);
  });

  test('taps count on coming back, and never twice', () async {
    final box = await open();
    await box.read(habitsProvider.notifier).toggle('h_1', today);
    await pumpEventQueue();
    widget
      ..tap('h_1', true)
      ..tap('h_2', true);
    final binding = TestWidgetsFlutterBinding.instance;
    for (final state in [
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]) {
      binding.handleAppLifecycleStateChanged(state);
    }
    await pumpEventQueue();
    expect(widget.done, [true, true]);

    final shows = widget.shows;
    binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await pumpEventQueue();
    expect(widget.shows, shows);
  });
}
