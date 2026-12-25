import 'package:flutter/semantics.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/day.dart';
import '../../core/progress.dart';
import '../../core/theme.dart';
import 'ranges.dart';

/// Draws one block of days in a single pass, so a whole year stays quick.
class HeatGrid extends StatelessWidget {
  const HeatGrid({
    super.key,
    required this.block,
    required this.progress,
    required this.ramp,
    required this.selected,
    required this.onPick,
    required this.gap,
    required this.radius,
    required this.showNumbers,
  });

  final HeatBlock block;
  final Progress progress;
  final List<Color> ramp;
  final Day selected;
  final ValueChanged<Day> onPick;
  final double gap, radius;
  final bool showNumbers;

  static const _labelHeight = 22.0;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final cell = (box.maxWidth - gap * (block.columns - 1)) / block.columns;
      final pitch = cell + gap;
      final height = _labelHeight + pitch * block.rows - gap;
      void pick(Offset at) {
        final day = _dayAt(at, pitch);
        if (day != null && day <= progress.today) onPick(day);
      }

      return GestureDetector(
        onTapUp: (details) => pick(details.localPosition),
        onLongPressStart: (details) => pick(details.localPosition),
        child: CustomPaint(
          size: Size(box.maxWidth, height),
          painter: _GridPainter(this, cell),
        ),
      );
    },
  );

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
  if (total == 0) return 'Before your first habit';
  return progress.isPerfect(day)
      ? 'Perfect day, $done of $total'
      : '$done of $total habits';
}

class _GridPainter extends CustomPainter {
  const _GridPainter(this.grid, this.cell);
  final HeatGrid grid;
  final double cell;

  Rect _rect(int i) {
    final byColumn = grid.block.byColumn;
    final column = byColumn ? i ~/ 7 : i % 7;
    final row = byColumn ? i % 7 : i ~/ 7;
    return Rect.fromLTWH(
      column * (cell + grid.gap),
      HeatGrid._labelHeight + row * (cell + grid.gap),
      cell,
      cell,
    );
  }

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
    // The heatmap sits on white in both looks, so its colours are fixed.
    final p = Palette.light;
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
    final progress = grid.progress;
    final paint = Paint();
    Rect? marked;
    for (final (i, day) in grid.block.cells.indexed) {
      if (day == null) continue;
      final rect = _rect(i);
      final total = progress.totalOn(day), done = progress.doneOn(day);
      final counts = day <= progress.today && total > 0;
      final shade = shadeFor(done, total);
      paint.color = counts ? grid.ramp[shade] : const Color(0xFFF4F6F4);
      canvas.drawRRect(
        RRect.fromRectAndRadius(rect, Radius.circular(grid.radius)),
        paint,
      );
      if (counts && grid.showNumbers) {
        final lightInk =
            shade == 6 || (grid.ramp == greenRamp ? shade == 5 : shade == 0);
        _text(
          canvas,
          '$done',
          TextStyle(
            fontFamily: 'Hanken Grotesk',
            fontSize: 15,
            fontWeight: FontWeight.w700,
            color: lightInk ? Colors.white : Palette.ink,
          ),
          rect.center,
          centred: true,
        );
      }
      if (day == grid.selected) marked = rect;
    }
    if (marked != null) {
      final small = cell < 12;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          marked.inflate(small ? 1.5 : 3),
          Radius.circular(grid.radius + (small ? 1.5 : 3)),
        ),
        Paint()
          ..color = Palette.ink
          ..style = PaintingStyle.stroke
          ..strokeWidth = small ? 1.5 : 2.5,
      );
    }
  }

  @override
  SemanticsBuilderCallback get semanticsBuilder =>
      (size) => [
        for (final (i, day) in grid.block.cells.indexed)
          if (day != null && day <= grid.progress.today)
            CustomPainterSemantics(
              rect: _rect(i),
              properties: SemanticsProperties(
                label: '${day.long}, ${describeDay(grid.progress, day)}',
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
      old.grid.block != grid.block ||
      old.grid.progress != grid.progress ||
      old.grid.ramp != grid.ramp ||
      old.grid.selected != grid.selected;
}
