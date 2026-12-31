import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/clock.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../account/account_service.dart';
import '../account/sign_in_page.dart';
import '../habits/dial.dart';
import '../habits/habits_controller.dart';
import '../moments/marks.dart';
import '../settings/settings_controller.dart';
import 'preview.dart';
import 'sample.dart';

class WelcomePage extends ConsumerWidget {
  const WelcomePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = Palette.of(context);
    void enter() => ref.read(settingsProvider.notifier).setWelcomed(true);
    return Scaffold(
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: maxContentWidth),
          child: Column(
            children: [
              const Expanded(
                child: ClipRect(
                  child: SizedBox.expand(
                    child: ExcludeSemantics(
                      child: CustomPaint(painter: _RingsPainter()),
                    ),
                  ),
                ),
              ),
              Container(
                width: double.infinity,
                padding: EdgeInsets.fromLTRB(
                  22,
                  26,
                  22,
                  18 + MediaQuery.paddingOf(context).bottom,
                ),
                decoration: BoxDecoration(
                  color: p.surface,
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(38),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        'One tap.\nOne grid.\nBuild streaks.',
                        style: display(38),
                      ),
                    ),
                    const SizedBox(height: 22),
                    BigButton('Get started', onTap: enter),
                    if (ref.watch(accountServiceProvider) != null)
                      BigButton(
                        'I have an account',
                        quiet: true,
                        onTap: () => SignInPage.open(context),
                      ),
                    if (isPreview)
                      BigButton(
                        'Look around with sample habits',
                        quiet: true,
                        onTap: () async {
                          await ref
                              .read(habitsProvider.notifier)
                              .replaceAll(
                                sampleHabits(ref.read(todayProvider)),
                              );
                          await addSampleMarks(
                            ref.read(marksProvider.notifier),
                            ref.read(todayProvider),
                          );
                          enter();
                        },
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Rings that fill up from the outside in, around a tick.
class _RingsPainter extends CustomPainter {
  const _RingsPainter();

  // Inner edge, outer edge, and the shade of each piece.
  static const _rings = [
    (112.0, 164.0, [6, 6, 5, 6, 5, 6]),
    (174.0, 226.0, [5, 4, 5, 3, 4, 5, 4, 5]),
    (236.0, 288.0, [3, 4, 2, 3, 3, 1, 3, 2, 3, 3]),
    (298.0, 350.0, [1, 2, 1, 0, 2, 1, 0, 1, 2, 0, 1, 1]),
    (360.0, 412.0, [0, 0, 1, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0, 0]),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final scale = size.width / 390;
    canvas
      ..translate(size.width / 2, size.height - 22 * scale)
      ..scale(scale);
    for (final (inner, outer, shades) in _rings) {
      final step = 180 / shades.length;
      for (final (i, shade) in shades.indexed) {
        paintPiece(
          canvas,
          ringPiece(Offset.zero, inner, outer, i * step, (i + 1) * step),
          greenRamp[shade],
        );
      }
    }
    canvas.drawPath(
      Path()
        ..moveTo(-37, -43)
        ..lineTo(-12, -18)
        ..lineTo(36, -70),
      Paint()
        ..color = Palette.green
        ..style = PaintingStyle.stroke
        ..strokeWidth = 17
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(_RingsPainter old) => false;
}
