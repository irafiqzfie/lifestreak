import 'package:flutter_test/flutter_test.dart';
import 'package:lifestreak/core/store.dart';
import 'package:lifestreak/core/widgets.dart';
import 'package:lifestreak/features/habits/habit_tile.dart';
import 'package:material_ui/material_ui.dart';

import 'app_test.dart' show label, oldList, open;

Future<void> show(WidgetTester tester, Widget child) => tester.pumpWidget(
  MaterialApp(
    home: Material(child: Column(children: [child])),
  ),
);

void main() {
  testWidgets('a deleted row folds away, untappable, and is gone after', (
    tester,
  ) async {
    var taps = 0;
    Widget rows(List<String> names) => LiveColumn(
      children: [
        for (final name in names)
          GestureDetector(
            key: ValueKey(name),
            onTap: () => taps++,
            child: SizedBox(height: 60, child: Text(name)),
          ),
      ],
    );
    double height() => tester.getSize(find.byType(LiveColumn)).height;
    await show(tester, rows(['a', 'b', 'c']));
    expect(height(), 180);

    await show(tester, rows(['a', 'c']));
    await tester.pump(const Duration(milliseconds: 60));
    expect(height(), inExclusiveRange(120, 180));
    // It folds where it was, not at the end.
    expect(
      tester.getTopLeft(find.text('b')).dy,
      lessThan(tester.getTopLeft(find.text('c')).dy),
    );
    await tester.tap(find.text('b'), warnIfMissed: false);
    expect(taps, 0);
    await tester.pumpAndSettle();
    expect(find.text('b'), findsNothing);
    expect(height(), 120);

    // Back before it has gone: nothing is lost.
    await show(tester, rows(['c']));
    await tester.pump(const Duration(milliseconds: 60));
    await show(tester, rows(['a', 'c']));
    await tester.pumpAndSettle();
    expect(height(), 120);
    await tester.tap(find.text('a'));
    expect(taps, 1);
  });

  testWidgets('a quick tap still dips the whole way', (tester) async {
    await show(
      tester,
      Press(onTap: () {}, child: const SizedBox(width: 100, height: 50)),
    );
    double width() => tester
        .getRect(
          find.descendant(
            of: find.byType(Press),
            matching: find.byType(SizedBox),
          ),
        )
        .width;
    await tester.tap(find.byType(Press));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 90));
    expect(width(), closeTo(92, .5));
    await tester.pumpAndSettle();
    expect(width(), 100);
  });

  testWidgets('with less motion, everything changes at once', (tester) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await open(tester, MemoryStore({'habit_list': oldList}));
    await tester.tap(find.text('Read'));
    await tester.pump();
    await tester.pump();
    expect(find.text('1 to go'), findsOne);
    expect(find.text('2 to go'), findsNothing);
    expect(tester.hasRunningAnimations, isFalse);

    // Deleting, where rows, questions and pages all change.
    await tester.longPress(find.text('Run'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete habit'));
    await tester.pump();
    await tester.pump();
    expect(tester.hasRunningAnimations, isFalse);
    await tester.tap(find.text('Delete for good'));
    await tester.pumpAndSettle();
    expect(find.byType(HabitTile), findsOne);
    await tester.tap(label('Heatmap'));
    await tester.pump();
    await tester.pump();
    expect(find.text('1 point'), findsOne);
    expect(tester.hasRunningAnimations, isFalse);
    expect(tester.takeException(), isNull);
  });
}
