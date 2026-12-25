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

/// Today's half ring: one piece for each habit, green once it's done.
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
          child: Stack(
            children: [
              for (var i = 0; i < n; i++)
                Positioned.fill(
                  child: TweenAnimationBuilder<double>(
                    tween: Tween(end: i < done.length && done[i] ? 1 : 0),
                    duration: motion(context, 260),
                    curve: Curves.easeOut,
                    builder: (context, t, _) => CustomPaint(
                      painter: _PiecePainter(
                        index: i,
                        of: n,
                        icon: i < icons.length ? icons[i] : null,
                        fill: Color.lerp(p.idle, Palette.green, t)!,
                        ink: Color.lerp(p.idleInk, Palette.ink, t)!,
                      ),
                    ),
                  ),
                ),
            ],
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
    required this.icon,
    required this.fill,
    required this.ink,
  });
  final int index, of;
  final Ico? icon;
  final Color fill, ink;

  @override
  void paint(Canvas canvas, Size size) {
    const centre = Offset(179, 176);
    const inner = 116.0, outer = 169.0;
    final step = 180 / of;
    final crowded = of > 10;
    final corner = crowded ? 5.0 : 10.0;
    paintPiece(
      canvas,
      ringPiece(
        centre,
        inner,
        outer,
        index * step,
        (index + 1) * step,
        gap: crowded ? 3 : 5,
        corner: corner,
      ),
      fill,
      corner: corner,
    );
    final arc = 142.5 * step * math.pi / 180;
    final iconSize = math.min(24.0, arc - 10);
    if (icon == null || iconSize < 12) return;
    final angle = math.pi + (index + .5) * step * math.pi / 180;
    final at = centre + Offset(math.cos(angle), math.sin(angle)) * 142.5;
    icon!.paint(canvas, at - Offset(iconSize / 2, iconSize / 2), iconSize, ink);
  }

  @override
  bool shouldRepaint(_PiecePainter old) =>
      old.fill != fill || old.ink != ink || old.of != of || old.icon != icon;
}
