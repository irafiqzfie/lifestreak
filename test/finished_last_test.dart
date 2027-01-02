import 'package:flutter_test/flutter_test.dart';
import 'package:lifestreak/core/store.dart';
import 'package:lifestreak/core/theme.dart';
import 'package:lifestreak/features/habits/habit_tile.dart';
import 'package:material_ui/material_ui.dart';

import 'app_test.dart' show label, now, open;

const _list =
    '[{"id":"a","name":"Read"},{"id":"b","name":"Run"},'
    '{"id":"c","name":"Cook"},{"id":"d","name":"Draw"}]';

void main() {
  List<String> names(WidgetTester tester) {
    final tiles = find.byType(HabitTile).evaluate().toList()
      ..sort((a, b) {
        double top(Element e) =>
            (e.renderObject! as RenderBox).localToGlobal(Offset.zero).dy;
        return top(a).compareTo(top(b));
      });
    return [for (final e in tiles) (e.widget as HabitTile).habit.name];
  }

  Color? colour(WidgetTester tester, String name) =>
      tester.widget<Text>(find.text(name)).style!.color;

  Future<void> rest(WidgetTester tester, [int ms = 1000]) async {
    await tester.pump(Duration(milliseconds: ms));
    await tester.pumpAndSettle();
  }

  Future<void> tap(WidgetTester tester, String name) async {
    await tester.ensureVisible(find.text(name));
    await tester.tap(find.text(name));
    await tester.pump();
  }

  testWidgets('a finished habit goes last and is muted, after a moment', (
    tester,
  ) async {
    await open(tester, MemoryStore({'habit_list': _list}));
    await tap(tester, 'Read');
    await tester.pump(const Duration(milliseconds: 900));
    expect(names(tester), ['Read', 'Run', 'Cook', 'Draw']);
    expect(colour(tester, 'Read'), Palette.light.text);

    // Another tap starts the wait again.
    await tap(tester, 'Run');
    await tester.pump(const Duration(milliseconds: 900));
    expect(names(tester).first, 'Read');
    await rest(tester, 100);
    expect(names(tester), ['Cook', 'Draw', 'Read', 'Run']);
    expect(colour(tester, 'Read'), Palette.light.muted);
    expect(colour(tester, 'Cook'), Palette.light.text);

    // The last one finished is the very last.
    await tap(tester, 'Cook');
    await rest(tester);
    expect(names(tester), ['Draw', 'Read', 'Run', 'Cook']);

    // Undone, it's bright at once and goes back to its own place.
    await tap(tester, 'Run');
    await tester.pump(const Duration(milliseconds: 500));
    expect(colour(tester, 'Run'), Palette.light.text);
    await rest(tester);
    expect(names(tester), ['Run', 'Draw', 'Read', 'Cook']);
  });

  testWidgets('a slip undone in time moves nothing', (tester) async {
    await open(tester, MemoryStore({'habit_list': _list}));
    await tap(tester, 'Read');
    await tester.pump(const Duration(milliseconds: 500));
    await tap(tester, 'Read');
    await rest(tester, 1500);
    expect(names(tester), ['Read', 'Run', 'Cook', 'Draw']);
  });

  testWidgets('nothing moves under a finger', (tester) async {
    await open(tester, MemoryStore({'habit_list': _list}));
    await tap(tester, 'Read');
    await tester.pump(const Duration(milliseconds: 900));
    final finger = await tester.startGesture(
      tester.getCenter(find.text('Draw')),
    );
    await tester.pump(const Duration(milliseconds: 300));
    expect(names(tester).first, 'Read');
    await finger.cancel();
    await rest(tester);
    expect(names(tester).last, 'Read');
  });

  testWidgets('rows glide from where they were', (tester) async {
    await open(tester, MemoryStore({'habit_list': _list}));
    double top(String name) => tester.getTopLeft(find.text(name)).dy;
    final first = top('Read'), second = top('Run'), last = top('Draw');
    await tap(tester, 'Read');
    await tester.pump(const Duration(milliseconds: 1000));
    await tester.pump();
    expect(top('Read'), closeTo(first, 1));
    expect(top('Run'), closeTo(second, 1));
    await tester.pump(const Duration(milliseconds: 80));
    expect(top('Read'), inExclusiveRange(first, last));
    await tester.pumpAndSettle();
    expect(top('Read'), closeTo(last, 1));
    expect(top('Run'), closeTo(first, 1));
  });

  testWidgets('opened with finished ones, they are last already', (
    tester,
  ) async {
    final day =
        '${now.year}-${'${now.month}'.padLeft(2, '0')}-${'${now.day}'.padLeft(2, '0')}';
    await open(
      tester,
      MemoryStore({'habit_list': _list, 'habit_log_b_$day': true}),
    );
    expect(names(tester), ['Read', 'Cook', 'Draw', 'Run']);
    expect(label('Arrange your habits'), findsOne);
  });
}
