import 'dart:ui' show lerpDouble;

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/icons.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../habits/dial.dart';
import '../settings/legal_page.dart';
import 'pro_controller.dart';
import 'shop.dart';

/// What Pro adds, its price, and the button to buy it.
class ProPage extends ConsumerStatefulWidget {
  const ProPage({super.key});

  static Future<void> open(BuildContext context) => Navigator.of(context).push(
    MaterialPageRoute<void>(
      fullscreenDialog: true,
      builder: (_) => const ProPage(),
    ),
  );

  @override
  ConsumerState<ProPage> createState() => _ProPageState();
}

class _ProPageState extends ConsumerState<ProPage> {
  bool _loading = true, _busy = false;
  String? _price, _message;
  int _problems = 0;

  String get _store => Theme.of(context).platform == TargetPlatform.android
      ? 'Google Play'
      : 'the App Store';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    String? price;
    try {
      price = await ref.read(shopProvider)?.price();
    } catch (error) {
      debugPrint('No price: $error');
    }
    if (!mounted) return;
    setState(() {
      _price = price;
      _loading = false;
    });
  }

  /// Runs [action] and shows the message it returns, if any.
  Future<void> _run(Future<String?> Function() action, String problem) async {
    setState(() {
      _busy = true;
      _message = null;
    });
    String? message;
    try {
      message = await action();
    } catch (error) {
      debugPrint('$problem $error');
      message = problem;
      _problems++;
    }
    if (!mounted) return;
    setState(() {
      _busy = false;
      _message = message;
    });
  }

  Future<void> _buy() => _run(
    () async => switch (await ref.read(proProvider.notifier).buy()) {
      BuyResult.bought => _thanks(),
      BuyResult.cancelled => null,
      BuyResult.waiting =>
        'Waiting for approval. Pro starts as soon as it’s approved.',
    },
    'The purchase didn’t go through. Please try again.',
  );

  String? _thanks() {
    Feel.reward();
    return null;
  }

  Future<void> _restore() => _run(
    () async => await ref.read(proProvider.notifier).restore()
        ? null
        : 'No earlier purchase was found.',
    'Your earlier purchase couldn’t be checked. Please try again.',
  );

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    final pro = ref.watch(proProvider);
    final safe = MediaQuery.paddingOf(context);
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: p.surface,
        body: Stack(
          children: [
            ListView(
              padding: EdgeInsets.zero,
              children: [
                ColoredBox(
                  color: Palette.ink,
                  child: Stack(
                    children: [
                      ExcludeSemantics(
                        child: SizedBox(
                          height: 270 + safe.top,
                          width: double.infinity,
                          child: ClipRect(
                            // With Pro, the rings light up from the inside.
                            child: TweenAnimationBuilder<double>(
                              tween: Tween(end: pro ? 1 : 0),
                              duration: motion(context, Pace.grow * 2),
                              builder: (context, t, _) =>
                                  CustomPaint(painter: _PiecesPainter(t)),
                            ),
                          ),
                        ),
                      ),
                      Positioned(
                        left: 0,
                        right: 0,
                        bottom: -1,
                        child: Container(
                          height: 38,
                          decoration: BoxDecoration(
                            color: p.surface,
                            borderRadius: const BorderRadius.vertical(
                              top: Radius.circular(38),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(
                      maxWidth: maxContentWidth,
                    ),
                    child: Padding(
                      padding: EdgeInsets.fromLTRB(22, 0, 22, 20 + safe.bottom),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Semantics(
                            header: true,
                            child: Rolling(
                              pro
                                  ? 'You have Pro.\nAdd all you like.'
                                  : 'Three is a start.\nGo unlimited.',
                              align: Alignment.centerLeft,
                              style: display(30),
                            ),
                          ),
                          const SizedBox(height: 14),
                          const _Compare(),
                          const SizedBox(height: 16),
                          Swap(
                            id: (pro, _price, _loading),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: pro ? _owned() : _forSale(),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
            Positioned(
              left: 16,
              top: safe.top + 10,
              child: RoundButton(
                icon: Ico.close,
                label: 'Close',
                onTap: () => Navigator.of(context).pop(),
              ),
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _owned() => [
    BigButton('Done', onTap: () => Navigator.of(context).pop()),
    if (ref.watch(shopProvider)?.canManage ?? false)
      BigButton(
        'Manage or cancel',
        quiet: true,
        onTap: _busy
            ? null
            : () => _run(() async {
                await ref.read(shopProvider)!.manage();
                await ref.read(proProvider.notifier).refresh();
                return null;
              }, 'That page couldn’t be opened. Please try again.'),
      )
    else
      Padding(
        padding: const EdgeInsets.only(top: 12),
        child: Muted(
          'You can cancel in $_store at any time.',
          align: TextAlign.center,
        ),
      ),
    _note(),
  ];

  List<Widget> _forSale() => [
    if (_price case final price?) ...[
      MergeSemantics(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: [
            const Expanded(
              child: Text(
                'Lifestreak Pro, one year',
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
              ),
            ),
            const SizedBox(width: 12),
            Text(price, style: display(22)),
          ],
        ),
      ),
      const SizedBox(height: 14),
      BigButton(_busy ? 'One moment' : 'Get Pro', onTap: _busy ? null : _buy),
      _note(),
      const SizedBox(height: 12),
      Muted(
        'Renews every year at this price until you cancel. You can cancel in '
        '$_store at any time, up to a day before it renews.',
        align: TextAlign.center,
      ),
    ] else if (_loading)
      const SizedBox(
        height: 60,
        child: Center(child: Muted('Getting the price', size: 15)),
      )
    else ...[
      Text(
        'Lifestreak can’t reach $_store right now.',
        textAlign: TextAlign.center,
      ),
      const SizedBox(height: 14),
      BigButton(
        'Try again',
        onTap: () {
          setState(() => _loading = true);
          _load();
        },
      ),
      _note(),
    ],
    BigButton(
      'Restore an earlier purchase',
      quiet: true,
      onTap: _busy ? null : _restore,
    ),
    Row(
      children: [
        for (final text in LegalText.values)
          Expanded(
            child: BigButton(
              text.title,
              quiet: true,
              onTap: () => LegalPage.open(context, text),
            ),
          ),
      ],
    ),
  ];

  Widget _note() => Notice(_message, problems: _problems);
}

class _Compare extends StatelessWidget {
  const _Compare();

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    final green = Theme.of(context).brightness == Brightness.dark
        ? greenRamp[2]
        : Palette.deepGreen;
    const strong = FontWeight.w700;
    TableRow row(String name, String free, String pro, {bool line = true}) =>
        TableRow(
          decoration: BoxDecoration(
            border: line ? Border(bottom: BorderSide(color: p.line)) : null,
          ),
          children: [
            for (final (text, colour, weight, align) in [
              (name, p.text, strong, TextAlign.start),
              (free, p.muted, FontWeight.w400, TextAlign.center),
              (pro, green, strong, TextAlign.center),
            ])
              Padding(
                padding: EdgeInsets.symmetric(vertical: name.isEmpty ? 4 : 13),
                child: Text(
                  text,
                  textAlign: align,
                  style: TextStyle(color: colour, fontWeight: weight),
                ),
              ),
          ],
        );
    return Table(
      columnWidths: const {
        0: FlexColumnWidth(1.6),
        1: FlexColumnWidth(),
        2: FlexColumnWidth(1.3),
      },
      children: [
        row('', 'Free', 'Pro', line: false),
        row('Habits', '$freeHabits', 'Unlimited'),
        row('Reminders', '$freeReminders', 'Multiple'),
        row('Friends', 'No', 'Yes'),
        row('Export', 'No', 'Yes'),
      ],
    );
  }
}

/// Half rings of pieces. Three are lit, or all of them with Pro.
class _PiecesPainter extends CustomPainter {
  const _PiecesPainter(this.t);

  /// From three pieces lit to all of them.
  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    final scale = (size.width / 390).clamp(.8, 1.4);
    canvas
      ..translate(size.width / 2, size.height - 54)
      ..scale(scale);
    for (final (ring, count) in const [6, 8, 10, 12, 14, 16].indexed) {
      final inner = 96.0 + ring * 62;
      final step = 180 / count;
      // Each ring starts a little after the one inside it.
      final on = Curves.easeOut.transform((t * 2.25 - ring * .25).clamp(0, 1));
      for (var i = 0; i < count; i++) {
        final first = ring == 0 && i < freeHabits;
        final lit = first || on > 0;
        final fade = lerpDouble(.22 - ring * .025, 1 - ring * .16, on)!;
        paintPiece(
          canvas,
          ringPiece(
            Offset.zero,
            inner,
            inner + 56,
            i * step,
            (i + 1) * step,
            gap: 6,
          ),
          first
              ? Palette.green
              : Color.lerp(Palette.ink, Palette.green, fade.clamp(0.0, 1.0))!,
        );
        if (!lit || ring > 0) continue;
        final drawn = first ? 1.0 : on;
        canvas.save();
        final middle = (i + .5) * step * 3.14159265 / 180;
        final at = Offset.fromDirection(3.14159265 + middle, inner + 28);
        Ico.check.paint(
          canvas,
          at - const Offset(12, 12),
          24,
          Palette.ink,
          weight: 2.8,
          drawn: drawn,
        );
        canvas.restore();
      }
    }
    final number = TextPainter(
      text: TextSpan(
        text: t > 0 ? '∞' : '$freeHabits',
        style: display(64, color: Colors.white, height: 1),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    number.paint(canvas, Offset(-number.width / 2, -number.height - 2));
    number.dispose();
  }

  @override
  bool shouldRepaint(_PiecesPainter old) => old.t != t;
}
