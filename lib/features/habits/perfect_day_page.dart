import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/clock.dart';
import '../../core/store.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import 'dial.dart';
import 'habits_controller.dart';
import 'today_page.dart' show TickCircle;

/// Shown once a day, right after the last habit is ticked.
class PerfectDayPage extends ConsumerWidget {
  const PerfectDayPage({super.key});

  static const _seen = 'perfect_day_seen';

  /// Opens the page if today just became perfect, and wasn't celebrated yet.
  static Future<void> celebrate(BuildContext context, WidgetRef ref) async {
    final store = ref.read(storeProvider);
    final today = ref.read(todayProvider);
    bool due() =>
        ref.read(progressProvider).isPerfect(today) &&
        store.read(_seen) != today.key;
    if (!due()) return;
    // Time to see the last piece fill up, and to undo a mistaken tap.
    await Future<void>.delayed(motion(context, 650));
    if (!context.mounted || !due()) return;
    if (ModalRoute.of(context)?.isCurrent == false) return;
    unawaited(store.write(_seen, today.key));
    Feel.reward();
    await Navigator.of(context).push(
      PageRouteBuilder<void>(
        transitionDuration: motion(context, 300),
        reverseTransitionDuration: motion(context, 200),
        pageBuilder: (_, _, _) => const PerfectDayPage(),
        transitionsBuilder: (_, animation, _, child) =>
            FadeTransition(opacity: animation, child: child),
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = Palette.of(context);
    final progress = ref.watch(progressProvider);
    final today = progress.today, run = progress.perfectRun;
    final week = run > 0 && run % 7 == 0;
    final filled = week ? 7 : run % 7;
    final pieces = progress.totalOn(today).clamp(1, 12);
    void close() => Navigator.of(context).pop();
    return Scaffold(
      backgroundColor: Palette.green,
      body: GestureDetector(
        behavior: HitTestBehavior.opaque,
        excludeFromSemantics: true,
        onTap: close,
        child: Column(
          children: [
            Expanded(
              child: ExcludeSemantics(
                child: ClipRect(
                  child: TweenAnimationBuilder<double>(
                    tween: Tween(begin: 0, end: 1),
                    duration: motion(context, 900),
                    builder: (context, t, _) => CustomPaint(
                      size: Size.infinite,
                      painter: _RingPainter(pieces: pieces, t: t),
                    ),
                  ),
                ),
              ),
            ),
            Container(
              width: double.infinity,
              padding: EdgeInsets.fromLTRB(
                22,
                28,
                22,
                18 + MediaQuery.paddingOf(context).bottom,
              ),
              decoration: BoxDecoration(
                color: p.surface,
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(38),
                ),
              ),
              child: Center(
                heightFactor: 1,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: maxContentWidth),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Semantics(
                        header: true,
                        child: Text(
                          week ? 'Perfect week' : 'Perfect day',
                          style: display(38),
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(_line(run), style: const TextStyle(fontSize: 18)),
                      const SizedBox(height: 20),
                      Semantics(
                        label: '$filled of 7 perfect days in a row',
                        excludeSemantics: true,
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            for (var i = 0; i < 7; i++)
                              // One after the other, once the ring is up.
                              TickCircle(
                                done: i < filled,
                                appearAfter: 500 + i * 90,
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 22),
                      BigButton('Done', onTap: close),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  static String _line(int run) => switch (run) {
    < 2 => 'Every habit done today.',
    6 => 'One more for a perfect week.',
    _ => '$run perfect days in a row.',
  };
}

/// A full ring, one piece for each habit, inside fainter rings.
class _RingPainter extends CustomPainter {
  const _RingPainter({required this.pieces, required this.t});
  final int pieces;
  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    final centre = Offset(size.width / 2, size.height / 2 + 10);
    // The ring is 310 wide, and leaves some room around it.
    final scale = (size.shortestSide / 366).clamp(.3, 1.3);
    canvas
      ..translate(centre.dx, centre.dy)
      ..scale(scale);
    for (final (radius, strength) in const [
      (190.0, .2),
      (240.0, .13),
      (290.0, .08),
      (340.0, .05),
    ]) {
      canvas.drawCircle(
        Offset.zero,
        radius,
        Paint()
          ..color = Colors.white.withValues(alpha: strength)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 34,
      );
    }
    final step = 360 / pieces;
    for (var i = 0; i < pieces; i++) {
      final start = .5 * i / pieces;
      final shown = Curves.easeOutBack.transform(
        ((t - start) / .5).clamp(0.0, 1.0),
      );
      if (shown <= 0) continue;
      canvas
        ..save()
        ..scale(shown);
      if (pieces == 1) {
        canvas.drawCircle(
          Offset.zero,
          124,
          Paint()
            ..color = Colors.white
            ..style = PaintingStyle.stroke
            ..strokeWidth = 56,
        );
      } else {
        paintPiece(
          canvas,
          ringPiece(
            Offset.zero,
            96,
            152,
            90 + i * step,
            90 + (i + 1) * step,
            gap: 9,
            corner: 14,
          ),
          Colors.white,
          corner: 14,
        );
      }
      canvas.restore();
    }
    final tick = Path()
      ..moveTo(-35, 2)
      ..lineTo(-10, 27)
      ..lineTo(38, -25);
    final line = tick.computeMetrics().first;
    final drawn = Curves.easeOut.transform(((t - .4) / .4).clamp(0.0, 1.0));
    if (drawn == 0) return;
    canvas.drawPath(
      line.extractPath(0, line.length * drawn),
      Paint()
        ..color = Palette.ink
        ..style = PaintingStyle.stroke
        ..strokeWidth = 17
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(_RingPainter old) => old.t != t || old.pieces != pieces;
}
