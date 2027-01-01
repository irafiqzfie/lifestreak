import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'icons.dart';
import 'motion.dart';
import 'theme.dart';

export 'motion.dart';

/// Phones are the target. Wider windows get a centred column.
const maxContentWidth = 460.0;

/// Anything tappable. Dips while held, and springs back.
class Press extends StatefulWidget {
  const Press({
    super.key,
    required this.onTap,
    required this.child,
    this.onLongPress,
    this.label,
    this.selected,
    this.checked,
    this.longPressHint,
  });

  final VoidCallback? onTap, onLongPress;
  final Widget child;
  final String? label, longPressHint;
  final bool? selected, checked;

  @override
  State<Press> createState() => _PressState();
}

class _PressState extends State<Press> with SingleTickerProviderStateMixin {
  bool _held = false, _focused = false;
  double _depth = .04;
  late final _dip = AnimationController(vsync: this)
    ..addStatusListener((status) {
      // A quick tap still gets its whole dip before it springs back.
      if (status == AnimationStatus.completed && !_held) _release();
    });

  void _hold() {
    _held = true;
    // About as many points for a small button as for a wide row.
    _depth = (8 / (context.size?.width ?? 200)).clamp(.03, .1);
    _dip.animateTo(1, duration: motion(context, Pace.dip));
  }

  void _letGo() {
    _held = false;
    if (_dip.value == 1) _release();
  }

  void _release() =>
      _dip.animateBack(0, duration: motion(context, Pace.spring));

  double get _scale {
    final back = _dip.status == AnimationStatus.reverse;
    final down = back
        ? 1 - Pace.bounce.transform(1 - _dip.value)
        : Curves.easeOut.transform(_dip.value);
    return 1 - _depth * down;
  }

  @override
  void dispose() {
    _dip.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      button: true,
      enabled: widget.onTap != null,
      label: widget.label,
      selected: widget.selected,
      checked: widget.checked,
      onLongPressHint: widget.longPressHint,
      excludeSemantics: widget.label != null,
      onTap: widget.onTap,
      onLongPress: widget.onLongPress,
      child: FocusableActionDetector(
        enabled: widget.onTap != null,
        mouseCursor: SystemMouseCursors.click,
        onShowFocusHighlight: (value) => setState(() => _focused = value),
        actions: {
          ActivateIntent: CallbackAction<ActivateIntent>(
            onInvoke: (_) => widget.onTap?.call(),
          ),
        },
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          excludeFromSemantics: true,
          onTap: widget.onTap,
          onLongPress: widget.onLongPress,
          onTapDown: (_) => _hold(),
          onTapUp: (_) => _letGo(),
          onTapCancel: _letGo,
          child: AnimatedBuilder(
            animation: _dip,
            builder: (context, child) =>
                Transform.scale(scale: _scale, child: child),
            child: DecoratedBox(
              position: DecorationPosition.foreground,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(24),
                border: _focused
                    ? Border.all(color: Palette.of(context).text, width: 3)
                    : null,
              ),
              child: widget.child,
            ),
          ),
        ),
      ),
    );
  }
}

class Panel extends StatelessWidget {
  const Panel({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(18),
    this.color,
  });
  final Widget child;
  final EdgeInsets padding;
  final Color? color;

  @override
  Widget build(BuildContext context) => Container(
    padding: padding,
    decoration: BoxDecoration(
      color: color ?? Palette.of(context).surface,
      borderRadius: BorderRadius.circular(30),
    ),
    child: child,
  );
}

class RoundButton extends StatelessWidget {
  const RoundButton({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
    this.on,
  });
  final Ico icon;
  final String label;

  /// For a button that switches something on and off.
  final bool? on;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Press(
    onTap: onTap,
    label: label,
    selected: on,
    child: Marked(
      on: on ?? false,
      builder: (context, fill, _) {
        final p = Palette.of(context);
        return Container(
          width: 48,
          height: 48,
          alignment: Alignment.center,
          decoration: BoxDecoration(color: p.surface, shape: BoxShape.circle),
          child: Stack(
            alignment: Alignment.center,
            children: [
              Transform.scale(
                scale: fill.clamp(0, 1),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: p.button,
                    shape: BoxShape.circle,
                  ),
                  child: const SizedBox.square(dimension: 48),
                ),
              ),
              Transform.scale(
                // Only the way past full shows, as a small hop.
                scale: 1 + (fill - 1).clamp(0, 1) * 2,
                child: LineIcon(
                  icon,
                  size: 23,
                  color: Color.lerp(p.text, p.onButton, fill.clamp(0, 1)),
                ),
              ),
            ],
          ),
        );
      },
    ),
  );
}

class BigButton extends StatelessWidget {
  const BigButton(
    this.text, {
    super.key,
    required this.onTap,
    this.quiet = false,
    this.color,
  });
  final String text;
  final VoidCallback? onTap;
  final bool quiet;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    return Press(
      onTap: onTap,
      child: AnimatedOpacity(
        duration: motion(context, Pace.quick),
        opacity: onTap == null ? .4 : 1,
        child: Container(
          constraints: BoxConstraints(minHeight: quiet ? 52 : 60),
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
          decoration: BoxDecoration(
            color: quiet ? null : color ?? p.button,
            borderRadius: BorderRadius.circular(30),
          ),
          child: Rolling(
            text,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: quiet ? 16 : 18,
              fontWeight: FontWeight.w700,
              color: quiet
                  ? color ?? p.text
                  : color == null
                  ? p.onButton
                  : Colors.white,
            ),
          ),
        ),
      ),
    );
  }
}

/// A row of choices where exactly one is on. The highlight slides to it.
class Choices<T> extends StatelessWidget {
  const Choices({
    super.key,
    required this.options,
    required this.value,
    required this.onPick,
    this.fit = false,
  });
  final Map<T, String> options;
  final T value;
  final ValueChanged<T> onPick;

  /// Size each choice to its word instead of sharing the row equally.
  final bool fit;

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: p.inset,
        borderRadius: BorderRadius.circular(26),
      ),
      child: LayoutBuilder(
        builder: (context, box) {
          final parts = [
            for (final name in options.values) fit ? name.length + 3 : 1,
          ];
          final part = box.maxWidth / parts.fold(0, (a, b) => a + b);
          final at = options.keys.toList().indexOf(value);
          return Stack(
            children: [
              if (at >= 0)
                AnimatedPositioned(
                  duration: motion(context, Pace.move),
                  curve: Pace.glide,
                  left: part * parts.take(at).fold(0, (a, b) => a + b),
                  width: part * parts[at],
                  height: 44,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: p.selected,
                      borderRadius: BorderRadius.circular(22),
                    ),
                  ),
                ),
              Row(
                children: [
                  for (final (i, MapEntry(:key, value: name))
                      in options.entries.indexed)
                    Expanded(
                      flex: parts[i],
                      child: Press(
                        onTap: () {
                          if (key != value) Feel.choose();
                          onPick(key);
                        },
                        label: name,
                        selected: key == value,
                        child: Container(
                          height: 44,
                          alignment: Alignment.center,
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: AnimatedDefaultTextStyle(
                              duration: motion(context, Pace.quick),
                              style: DefaultTextStyle.of(context).style.merge(
                                TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w700,
                                  color: key == value ? p.text : p.muted,
                                ),
                              ),
                              child: Text(name),
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ],
          );
        },
      ),
    );
  }
}

/// The small line and large title at the top of a main page.
class PageHead extends StatelessWidget {
  const PageHead({
    super.key,
    required this.over,
    required this.title,
    required this.trailing,
    this.value,
  });
  final String over, title;

  /// The number in the title, which decides which way it rolls.
  final int? value;
  final Widget trailing;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Muted(over),
            Semantics(
              container: true,
              header: true,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Rolling(
                  title,
                  value: value,
                  align: Alignment.centerLeft,
                  style: display(28),
                ),
              ),
            ),
          ],
        ),
      ),
      const SizedBox(width: 12),
      trailing,
    ],
  );
}

/// A page opened on top of the main ones, with a back button.
class SubPage extends StatelessWidget {
  const SubPage({super.key, required this.title, required this.children});
  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      bottom: false,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: maxContentWidth),
          child: ListView(
            padding: EdgeInsets.fromLTRB(
              16,
              10,
              16,
              28 + MediaQuery.paddingOf(context).bottom,
            ),
            children: [
              Row(
                children: [
                  RoundButton(
                    icon: Ico.back,
                    label: 'Back',
                    onTap: () => Navigator.of(context).pop(),
                  ),
                  Expanded(
                    child: Semantics(
                      container: true,
                      header: true,
                      child: Text(
                        title,
                        textAlign: TextAlign.center,
                        style: display(19),
                      ),
                    ),
                  ),
                  const SizedBox(width: 48),
                ],
              ),
              const SizedBox(height: 16),
              ...children,
            ],
          ),
        ),
      ),
    ),
  );
}

class Muted extends StatelessWidget {
  const Muted(this.text, {super.key, this.size = 14, this.align});
  final String text;
  final double size;
  final TextAlign? align;

  @override
  Widget build(BuildContext context) => Text(
    text,
    textAlign: align,
    style: TextStyle(fontSize: size, color: Palette.of(context).muted),
  );
}

class SectionTitle extends StatelessWidget {
  const SectionTitle(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(4, 22, 4, 10),
    child: Semantics(
      container: true,
      header: true,
      child: Text(text, style: display(18)),
    ),
  );
}

/// A line that opens another page.
class MoreRow extends StatelessWidget {
  const MoreRow({
    super.key,
    required this.name,
    required this.note,
    required this.onTap,
  });
  final String name, note;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Press(
    onTap: onTap,
    child: ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 60),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  style: const TextStyle(
                    fontSize: 17,
                    height: 1.25,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Muted(note),
              ],
            ),
          ),
          LineIcon(Ico.go, size: 20, color: Palette.of(context).muted),
        ],
      ),
    ),
  );
}

/// How far something has come, from 0 to 1, as a thin bar.
class Meter extends StatelessWidget {
  const Meter(this.value, {super.key, this.height = 10, this.colour});
  final double value, height;
  final Color? colour;

  @override
  Widget build(BuildContext context) => Container(
    height: height,
    alignment: Alignment.centerLeft,
    decoration: BoxDecoration(
      color: Palette.of(context).inset,
      borderRadius: BorderRadius.circular(height / 2),
    ),
    child: LayoutBuilder(
      builder: (context, box) => Grow(
        to: value.clamp(0, 1),
        builder: (context, value) => Container(
          width: value == 0
              ? 0
              : math.min(box.maxWidth, math.max(height, box.maxWidth * value)),
          height: height,
          decoration: BoxDecoration(
            color: colour ?? Palette.green,
            borderRadius: BorderRadius.circular(height / 2),
          ),
        ),
      ),
    ),
  );
}

/// "1 day", "2 days".
String count(int n, String thing) => '$n $thing${n == 1 ? '' : 's'}';

/// A button inside a card.
class SmallButton extends StatelessWidget {
  const SmallButton(
    this.text, {
    super.key,
    required this.onTap,
    this.quiet = false,
    this.icon,
    this.sent = false,
  });
  final String text;
  final VoidCallback? onTap;
  final bool quiet;
  final Ico? icon;

  /// Draws a tick before the words, once what it does is done.
  final bool sent;

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    final ink = quiet ? p.text : p.onButton;
    return Press(
      onTap: onTap,
      child: AnimatedOpacity(
        duration: motion(context, Pace.quick),
        opacity: onTap == null ? .5 : 1,
        child: Container(
          constraints: const BoxConstraints(minHeight: 48),
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: BoxDecoration(
            color: quiet ? p.inset : p.button,
            borderRadius: BorderRadius.circular(26),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Marked(
                on: sent,
                builder: (context, fill, _) => Padding(
                  padding: EdgeInsets.only(
                    right: icon != null || fill > 0 ? 8 : 0,
                  ),
                  child: SizedBox(
                    width: icon == null ? 20 * fill.clamp(0, 1) : 20,
                    height: 20,
                    child: fill > 0
                        ? CustomPaint(painter: _DrawnTick(fill, ink))
                        : icon == null
                        ? null
                        : LineIcon(icon!, size: 20, color: ink),
                  ),
                ),
              ),
              Flexible(
                child: Rolling(
                  text,
                  textAlign: TextAlign.center,
                  style: TextStyle(fontWeight: FontWeight.w700, color: ink),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DrawnTick extends CustomPainter {
  const _DrawnTick(this.drawn, this.color);
  final double drawn;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) => Ico.check.paint(
    canvas,
    Offset.zero,
    20,
    color,
    weight: 2.6,
    drawn: drawn,
  );

  @override
  bool shouldRepaint(_DrawnTick old) =>
      old.drawn != drawn || old.color != color;
}

/// A round highlight around one of several things to choose from.
class ChoiceEdge extends StatelessWidget {
  const ChoiceEdge({
    super.key,
    required this.on,
    required this.radius,
    required this.padding,
    required this.child,
    this.minHeight = 0,
  });
  final bool on;
  final double radius, minHeight;
  final EdgeInsets padding;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    return AnimatedContainer(
      duration: motion(context, Pace.move),
      curve: Pace.glide,
      constraints: BoxConstraints(minHeight: minHeight),
      padding: padding,
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(width: 3, color: on ? p.text : p.surface),
      ),
      child: child,
    );
  }
}

/// The question before something is deleted, in place of the button that asked
/// for it.
class AskFirst extends StatelessWidget {
  const AskFirst({
    super.key,
    required this.asking,
    required this.button,
    required this.question,
  });
  final bool asking;
  final Widget button, question;

  @override
  Widget build(BuildContext context) =>
      Swap(id: asking, child: asking ? question : button);
}
