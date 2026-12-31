import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/icons.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';

/// One piece of a half ring, from [start] to [end] degrees, where 0 is the
/// left end and 180 the right end.
Path ringPiece(
  Offset centre,
  double inner,
  double outer,
  double start,
  double end, {
  double gap = 7,
  double corner = 10,
}) {
  // The outline is drawn with a thick round pen, which softens the corners.
  final o = corner / 2;
  final r0 = inner + o, r1 = outer - o;
  double trim(double r) => (gap / 2 + o) / r;
  final a = math.pi + start * math.pi / 180;
  final b = math.pi + end * math.pi / 180;
  return Path()
    ..arcTo(
      Rect.fromCircle(center: centre, radius: r1),
      a + trim(r1),
      math.max(0.0, b - a - 2 * trim(r1)),
      true,
    )
    ..arcTo(
      Rect.fromCircle(center: centre, radius: r0),
      b - trim(r0),
      -math.max(0.0, b - a - 2 * trim(r0)),
      false,
    )
    ..close();
}

void paintPiece(Canvas canvas, Path path, Color color, {double corner = 10}) {
  canvas
    ..drawPath(path, Paint()..color = color)
    ..drawPath(
      path,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = corner
        ..strokeJoin = StrokeJoin.round,
    );
}

/// Today's half ring: one piece for each habit. It fills with green from its
/// middle, like the tick beside the habit.
class Dial extends StatelessWidget {
  const Dial({super.key, required this.icons, required this.done});
  final List<Ico> icons;
  final List<bool> done;

  static const size = Size(358, 182);

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    // With no habits yet, six blank pieces show what will fill up.
    final n = icons.isEmpty ? 6 : icons.length;
    return ExcludeSemantics(
      child: FittedBox(
        child: SizedBox.fromSize(
          size: size,
          child: ClipRect(
            // The pieces make room for a new habit, and close up after one
            // is deleted.
            child: TweenAnimationBuilder<double>(
              tween: Tween(end: 180 / n),
              duration: motion(context, Pace.grow),
              curve: Pace.glide,
              builder: (context, step, _) => Stack(
                children: [
                  for (var i = 0; i < n; i++)
                    Positioned.fill(
                      child: Marked(
                        on: i < done.length && done[i],
                        builder: (context, fill, _) => CustomPaint(
                          painter: _PiecePainter(
                            index: i,
                            of: n,
                            step: step,
                            icon: i < icons.length ? icons[i] : null,
                            done: fill,
                            idle: p.idle,
                            idleInk: p.idleInk,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _PiecePainter extends CustomPainter {
  const _PiecePainter({
    required this.index,
    required this.of,
    required this.step,
    required this.icon,
    required this.done,
    required this.idle,
    required this.idleInk,
  });
  final int index, of;

  /// Degrees for each piece.
  final double step, done;
  final Ico? icon;
  final Color idle, idleInk;

  @override
  void paint(Canvas canvas, Size size) {
    const centre = Offset(179, 176);
    const inner = 116.0, outer = 169.0;
    final crowded = of > 10;
    final corner = crowded ? 5.0 : 10.0;
    final piece = ringPiece(
      centre,
      inner,
      outer,
      index * step,
      (index + 1) * step,
      gap: crowded ? 3 : 5,
      corner: corner,
    );
    final angle = math.pi + (index + .5) * step * math.pi / 180;
    final at = centre + Offset(math.cos(angle), math.sin(angle)) * 142.5;
    if (done < 1) paintPiece(canvas, piece, idle, corner: corner);
    if (done > 0) {
      canvas
        ..save()
        ..translate(at.dx, at.dy)
        ..scale(done)
        ..translate(-at.dx, -at.dy);
      paintPiece(canvas, piece, Palette.green, corner: corner);
      canvas.restore();
    }
    final arc = 142.5 * step * math.pi / 180;
    final iconSize = math.min(24.0, arc - 10);
    if (icon == null || iconSize < 12) return;
    icon!.paint(
      canvas,
      at - Offset(iconSize / 2, iconSize / 2),
      iconSize,
      Color.lerp(idleInk, Palette.ink, done.clamp(0, 1))!,
    );
  }

  @override
  bool shouldRepaint(_PiecePainter old) =>
      old.done != done ||
      old.step != step ||
      old.idle != idle ||
      old.idleInk != idleInk ||
      old.of != of ||
      old.icon != icon;
}
