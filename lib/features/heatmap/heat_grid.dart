import 'package:flutter/foundation.dart';
import 'package:flutter/semantics.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/day.dart';
import '../../core/motion.dart';
import '../../core/icons.dart';
import '../../core/progress.dart';
import '../../core/theme.dart';
import 'ranges.dart';

/// Every block of a time view, for my days or a friend's.
class HeatBlocks extends StatelessWidget {
  const HeatBlocks({
    super.key,
    required this.range,
    required this.today,
    required this.counts,
    required this.describe,
    required this.ramp,
    required this.selected,
    required this.sunday,
    required this.onPick,
    this.marked = const {},
  });
  final HeatRange range;
  final Day today, selected;
  final DayCounts counts;
  final String Function(Day) describe;
  final List<Color> ramp;
  final bool sunday;
  final ValueChanged<Day> onPick;

  /// Days with a star on them.
  final Set<Day> marked;

  @override
  Widget build(BuildContext context) {
    final (across, gap, radius) = switch (range) {
      HeatRange.days90 => (1, 4.0, 6.0),
      HeatRange.week || HeatRange.month => (1, 6.0, 12.0),
      HeatRange.quarter => (2, 4.0, 6.0),
      HeatRange.year => (3, 3.0, 3.5),
    };
    const between = 14.0;
    // Another view takes the place of this one; other colours blend in.
    return Swap(
      id: range,
      child: TweenAnimationBuilder(
        tween: _RampTween(end: ramp),
        duration: motion(context, Pace.move),
        builder: (context, ramp, _) => LayoutBuilder(
          builder: (context, box) => Wrap(
            spacing: between,
            runSpacing: between,
            children: [
              for (final block in blocksFor(range, today, sunday: sunday))
                SizedBox(
                  width: ((box.maxWidth - between * (across - 1)) / across)
                      .floorToDouble(),
                  child: HeatGrid(
                    block: block,
                    today: today,
                    counts: counts,
                    describe: describe,
                    ramp: ramp,
                    selected: selected,
                    marked: marked,
                    onPick: onPick,
                    gap: gap,
                    radius: radius,
                    showNumbers:
                        range == HeatRange.week || range == HeatRange.month,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RampTween extends Tween<List<Color>> {
  _RampTween({super.end});

  @override
  List<Color> lerp(double t) => t == 1
      ? end!
      : [
          for (final (i, colour) in begin!.indexed)
            Color.lerp(colour, end![i], t)!,
        ];
}

/// Draws one block of days in a single pass, so a whole year stays quick.
class HeatGrid extends StatelessWidget {
  const HeatGrid({
    super.key,
    required this.block,
    required this.today,
    required this.counts,
    required this.describe,
    required this.ramp,
    required this.selected,
    required this.marked,
    required this.onPick,
    required this.gap,
    required this.radius,
    required this.showNumbers,
  });

  final HeatBlock block;
  final Day today, selected;
  final DayCounts counts;

  /// What a day is read out as.
  final String Function(Day) describe;
  final List<Color> ramp;
  final Set<Day> marked;
  final ValueChanged<Day> onPick;
  final double gap, radius;
  final bool showNumbers;

  static const _labelHeight = 22.0;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final p = Palette.of(context);
      final cell = (box.maxWidth - gap * (block.columns - 1)) / block.columns;
      final pitch = cell + gap;
      final height = _labelHeight + pitch * block.rows - gap;
      void pick(Offset at) {
        final day = _dayAt(at, pitch);
        if (day == null || day > today) return;
        if (day != selected) Feel.choose();
        onPick(day);
      }

      return GestureDetector(
        onTapUp: (details) => pick(details.localPosition),
        onLongPressStart: (details) => pick(details.localPosition),
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Grow(
              builder: (context, grown) => CustomPaint(
                size: Size(box.maxWidth, height),
                painter: _GridPainter(this, cell, grown, p),
              ),
            ),
            if (_selectedRect(cell) case final rect?)
              // Slides to the day that was picked.
              Positioned.fill(
                child: IgnorePointer(
                  child: TweenAnimationBuilder<Rect?>(
                    tween: RectTween(begin: rect.inflate(cell / 2), end: rect),
                    duration: motion(context, Pace.move),
                    curve: Pace.glide,
                    builder: (context, rect, _) => CustomPaint(
                      painter: _EdgePainter(
                        rect!,
                        radius,
                        p.text,
                        small: cell < 12,
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      );
    },
  );

  Rect _rect(int i, double cell) {
    final column = block.byColumn ? i ~/ 7 : i % 7;
    final row = block.byColumn ? i % 7 : i ~/ 7;
    return Rect.fromLTWH(
      column * (cell + gap),
      _labelHeight + row * (cell + gap),
      cell,
      cell,
    );
  }

  Rect? _selectedRect(double cell) {
    final i = block.cells.indexOf(selected);
    return i < 0 ? null : _rect(i, cell);
  }

  Day? _dayAt(Offset at, double pitch) {
    final column = at.dx ~/ pitch;
    final row = ((at.dy - _labelHeight) / pitch).floor();
    if (row < 0 || row >= block.rows || column >= block.columns) return null;
    final i = block.byColumn ? column * 7 + row : row * 7 + column;
    return i < block.cells.length ? block.cells[i] : null;
  }
}

String describeDay(Progress progress, Day day) {
  final done = progress.doneOn(day), total = progress.totalOn(day);
  if (progress.firstDay == null) return 'No habits yet';
  if (day < progress.firstDay!) return 'Before your first habit';
  if (total == 0) return 'Rest day';
  return progress.isPerfect(day)
      ? 'Perfect day, $done of $total'
      : '$done of $total habits';
}

class _GridPainter extends CustomPainter {
  const _GridPainter(this.grid, this.cell, this.grown, this.p);
  final HeatGrid grid;
  final double cell;

  /// From 0 to 1 while the squares come up, one column after another.
  final double grown;
  final Palette p;

  Rect _rect(int i) => grid._rect(i, cell);

  void _text(
    Canvas canvas,
    String text,
    TextStyle style,
    Offset at, {
    bool centred = false,
  }) {
    final painter = TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: TextDirection.ltr,
    )..layout();
    painter.paint(
      canvas,
      centred ? at - Offset(painter.width / 2, painter.height / 2) : at,
    );
    painter.dispose();
  }

  @override
  void paint(Canvas canvas, Size size) {
    final centred = grid.showNumbers;
    for (final MapEntry(key: column, value: label)
        in grid.block.marks.entries) {
      _text(
        canvas,
        label,
        TextStyle(
          fontFamily: 'Hanken Grotesk',
          fontSize: 13,
          fontWeight: FontWeight.w600,
          color: p.muted,
        ),
        Offset(
          column * (cell + grid.gap) + (centred ? cell / 2 : 0),
          centred ? 8 : 0,
        ),
        centred: centred,
      );
    }
    final counted = grid.counts;
    final paint = Paint();
    for (final (i, day) in grid.block.cells.indexed) {
      if (day == null) continue;
      final full = _rect(i);
      final start = full.left / size.width * .5;
      final up = ((grown - start) * 2).clamp(0.0, 1.0);
      if (up == 0) continue;
      final rect = Rect.fromCenter(
        center: full.center,
        width: full.width * up,
        height: full.height * up,
      );
      final total = counted.totalOn(day), done = counted.doneOn(day);
      final counts = day <= grid.today && total > 0;
      final shade = shadeFor(done, total);
      paint.color = counts ? grid.ramp[shade] : p.blankDay;
      canvas.drawRRect(
        RRect.fromRectAndRadius(rect, Radius.circular(grid.radius)),
        paint,
      );
      final ink = paint.color.computeLuminance() < .2
          ? Colors.white
          : Palette.ink;
      // What's written on a square waits until it's all there.
      if (up < 1) continue;
      if (grid.marked.contains(day)) _star(canvas, rect, ink);
      if (counts && grid.showNumbers) {
        _text(
          canvas,
          '$done',
          TextStyle(
            fontFamily: 'Hanken Grotesk',
            fontSize: 15,
            fontWeight: FontWeight.w700,
            color: ink,
          ),
          rect.center,
          centred: true,
        );
      }
    }
  }

  /// A star, in the corner where the number has the middle. Tiny squares get
  /// a dot, as a star would be a smudge there.
  void _star(Canvas canvas, Rect rect, Color ink) {
    final paint = Paint()..color = ink;
    if (cell < 14) {
      canvas.drawCircle(rect.center, cell * .2, paint);
      return;
    }
    final size = grid.showNumbers ? 13.0 : cell * .72;
    final at = grid.showNumbers
        ? rect.topRight + Offset(-size - 3, 3)
        : rect.center - Offset(size / 2, size / 2);
    canvas
      ..save()
      ..translate(at.dx, at.dy)
      ..scale(size / 24)
      ..drawPath(Ico.star.path, paint)
      ..restore();
  }

  @override
  SemanticsBuilderCallback get semanticsBuilder =>
      (size) => [
        for (final (i, day) in grid.block.cells.indexed)
          if (day != null && day <= grid.today)
            CustomPainterSemantics(
              rect: _rect(i),
              properties: SemanticsProperties(
                label:
                    '${day.long}, ${grid.describe(day)}'
                    '${grid.marked.contains(day) ? ', meaningful' : ''}',
                selected: day == grid.selected,
                button: true,
                textDirection: TextDirection.ltr,
                onTap: () => grid.onPick(day),
              ),
            ),
      ];

  @override
  bool shouldRepaint(_GridPainter old) =>
      old.cell != cell ||
      old.grown != grown ||
      old.p != p ||
      old.grid.block != grid.block ||
      old.grid.counts != grid.counts ||
      old.grid.today != grid.today ||
      !setEquals(old.grid.marked, grid.marked) ||
      old.grid.ramp != grid.ramp ||
      old.grid.selected != grid.selected;
}

/// The outline around the chosen day.
class _EdgePainter extends CustomPainter {
  const _EdgePainter(this.rect, this.radius, this.color, {required this.small});
  final Rect rect;
  final double radius;
  final Color color;
  final bool small;

  @override
  void paint(Canvas canvas, Size size) {
    final room = small ? 1.5 : 3.0;
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        rect.inflate(room),
        Radius.circular(radius + room),
      ),
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = small ? 1.5 : 2.5,
    );
  }

  @override
  bool shouldRepaint(_EdgePainter old) =>
      old.rect != rect ||
      old.color != color ||
      old.radius != radius ||
      old.small != small;
}
