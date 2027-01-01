import 'package:flutter/widgets.dart';
import 'package:path_parsing/path_parsing.dart';

/// Line icons drawn on a 24 by 24 grid.
enum Ico {
  run('M3 17h4l3-5 3 7 3-9 2 4h3'),
  book(
    'M12 6c-2-1.6-5-2-8-2v14c3 0 6 .4 8 2 2-1.6 5-2 8-2V4c-3 0-6 .4-8 2zM12 6v14',
  ),
  leaf('M5 19c0-9 5-14 15-14 0 10-5 15-13 14M5 19c2-5 5-7 9-9'),
  moon('M20 14.5A8.5 8.5 0 0 1 9.5 4 8.5 8.5 0 1 0 20 14.5z'),
  walk(
    'M11.2 4.5a1.8 1.8 0 1 0 3.6 0a1.8 1.8 0 1 0 -3.6 0M9 21l3-6-2-3 1-5 4 3 3 1M12 15l3 6M11 7l-4 2-1 4',
  ),
  pot(
    'M5 10h14v7a3 3 0 0 1-3 3H8a3 3 0 0 1-3-3zM2.5 12H5M19 12h2.5M9 6.5V4M12 6.5V3M15 6.5V4',
  ),
  drop('M12 3.5c4 4.5 6 7.3 6 10.5a6 6 0 0 1-12 0c0-3.2 2-6 6-10.5z'),
  pen('M4 20l1-4L16.5 4.5l3 3L8 19z'),
  star('M12 4l2.4 5 5.6.7-4.1 3.8 1.1 5.5-5-2.7-5 2.7 1.1-5.5L4 9.7 9.6 9z'),
  flame(
    'M12 3c1 4 5.5 5.5 5.5 11a5.5 5.5 0 0 1-11 0c0-2.5 1.5-3.5 2-5.5 1.5.5 2 1.5 2.5 2.5C12 9 12.5 6 12 3z',
  ),
  heart(
    'M12 20C6 15.5 3.5 12.3 3.5 9A4.4 4.4 0 0 1 12 7.3 4.4 4.4 0 0 1 20.5 9c0 3.3-2.5 6.5-8.5 11z',
  ),
  sun(
    'M8 12a4 4 0 1 0 8 0a4 4 0 1 0 -8 0M12 3v2M12 19v2M3 12h2M19 12h2M5.6 5.6L7 7M17 17l1.4 1.4M18.4 5.6L17 7M7 17l-1.4 1.4',
  ),
  today(
    'M3.5 12a8.5 8.5 0 1 0 17 0a8.5 8.5 0 1 0 -17 0M8.5 12.2l2.5 2.5 4.5-5',
  ),
  grid(
    'M5.5 4h3.5a1.5 1.5 0 0 1 1.5 1.5v3.5a1.5 1.5 0 0 1-1.5 1.5h-3.5a1.5 1.5 0 0 1-1.5-1.5v-3.5a1.5 1.5 0 0 1 1.5-1.5z'
    'M15 4h3.5a1.5 1.5 0 0 1 1.5 1.5v3.5a1.5 1.5 0 0 1-1.5 1.5h-3.5a1.5 1.5 0 0 1-1.5-1.5v-3.5a1.5 1.5 0 0 1 1.5-1.5z'
    'M5.5 13.5h3.5a1.5 1.5 0 0 1 1.5 1.5v3.5a1.5 1.5 0 0 1-1.5 1.5h-3.5a1.5 1.5 0 0 1-1.5-1.5v-3.5a1.5 1.5 0 0 1 1.5-1.5z'
    'M15 13.5h3.5a1.5 1.5 0 0 1 1.5 1.5v3.5a1.5 1.5 0 0 1-1.5 1.5h-3.5a1.5 1.5 0 0 1-1.5-1.5v-3.5a1.5 1.5 0 0 1 1.5-1.5z',
  ),
  gear(
    'M4 7h9M17 7h3M4 17h3M11 17h9M13 7a2 2 0 1 0 4 0a2 2 0 1 0 -4 0M7 17a2 2 0 1 0 4 0a2 2 0 1 0 -4 0',
  ),
  people(
    'M5.5 8a3.5 3.5 0 1 0 7 0a3.5 3.5 0 1 0 -7 0M2.5 20c.5-4 3-6 6.5-6s6 2 6.5 6M16 5a3.5 3.5 0 0 1 0 6.5M18 14.5c2 .8 3.2 2.7 3.5 5.5',
  ),
  flag('M6 21V4M6 5h12l-2.5 4 2.5 4H6'),
  lock(
    'M7.5 11h9a2.5 2.5 0 0 1 2.5 2.5v4a2.5 2.5 0 0 1-2.5 2.5h-9a2.5 2.5 0 0 1-2.5-2.5v-4a2.5 2.5 0 0 1 2.5-2.5zM8 11V8a4 4 0 0 1 8 0v3',
  ),
  bell('M6 16V11a6 6 0 0 1 12 0v5l1.5 2h-15zM10 21h4'),
  drag('M5 9.5h14M5 14.5h14'),
  plus('M12 5v14M5 12h14'),
  minus('M5 12h14'),
  check('M5 12.5l4.5 4.5L19 7.5'),
  close('M6 6l12 12M18 6L6 18'),
  back('M14.5 5.5L8 12l6.5 6.5'),
  go('M9.5 5.5L16 12l-6.5 6.5'),
  down('M5.5 9.5L12 16l6.5-6.5');

  const Ico(this.data);
  final String data;

  static final _paths = <Ico, Path>{};
  Path get path => _paths.putIfAbsent(this, () {
    final proxy = _Proxy();
    writeSvgPathDataToPath(data, proxy);
    return proxy.path;
  });

  /// The first part of the line, for drawing it bit by bit.
  Path _part(double drawn) {
    final part = Path();
    for (final line in path.computeMetrics()) {
      part.addPath(line.extractPath(0, line.length * drawn), Offset.zero);
    }
    return part;
  }

  /// Draws the icon with its top-left corner at [at], or only as much of its
  /// line as [drawn].
  void paint(
    Canvas canvas,
    Offset at,
    double size,
    Color color, {
    double weight = 1.9,
    double drawn = 1,
  }) {
    if (drawn <= 0) return;
    canvas
      ..save()
      ..translate(at.dx, at.dy)
      ..scale(size / 24)
      ..drawPath(
        drawn >= 1 ? path : _part(drawn),
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = weight
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round,
      )
      ..restore();
  }
}

/// The icons a habit can have, by saved name, with a spoken label.
const habitIcons = <String, (Ico, String)>{
  'drop': (Ico.drop, 'Water'),
  'book': (Ico.book, 'Book'),
  'run': (Ico.run, 'Exercise'),
  'leaf': (Ico.leaf, 'Calm'),
  'pen': (Ico.pen, 'Writing'),
  'moon': (Ico.moon, 'Night'),
  'walk': (Ico.walk, 'Walk'),
  'pot': (Ico.pot, 'Cooking'),
  'sun': (Ico.sun, 'Morning'),
  'heart': (Ico.heart, 'Health'),
  'flame': (Ico.flame, 'Energy'),
  'star': (Ico.star, 'Star'),
};

Ico habitIcon(String name) => habitIcons[name]?.$1 ?? Ico.star;

class LineIcon extends StatelessWidget {
  const LineIcon(
    this.icon, {
    super.key,
    this.size = 22,
    this.color,
    this.weight = 1.9,
  });

  final Ico icon;
  final double size, weight;
  final Color? color;

  @override
  Widget build(BuildContext context) => CustomPaint(
    size: Size.square(size),
    painter: _IconPainter(
      icon,
      color ?? DefaultTextStyle.of(context).style.color!,
      weight,
    ),
  );
}

class _IconPainter extends CustomPainter {
  const _IconPainter(this.icon, this.color, this.weight);
  final Ico icon;
  final Color color;
  final double weight;

  @override
  void paint(Canvas canvas, Size size) =>
      icon.paint(canvas, Offset.zero, size.width, color, weight: weight);

  @override
  bool shouldRepaint(_IconPainter old) =>
      old.icon != icon || old.color != color || old.weight != weight;
}

class _Proxy extends PathProxy {
  final path = Path();
  @override
  void close() => path.close();
  @override
  void cubicTo(double a, double b, double c, double d, double e, double f) =>
      path.cubicTo(a, b, c, d, e, f);
  @override
  void lineTo(double x, double y) => path.lineTo(x, y);
  @override
  void moveTo(double x, double y) => path.moveTo(x, y);
}
