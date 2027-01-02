/// How the app moves. Each kind of action has one movement and one touch,
/// used everywhere that action exists:
///
/// | Action                      | Movement                 | Here           |
/// |-----------------------------|--------------------------|----------------|
/// | Press anything              | dips, springs back       | `Press`        |
/// | Mark: tick, star            | fills from the middle    | [Marked]       |
/// | Take a mark back            | the same, quick and flat | [Marked]       |
/// | Choose one of several       | the highlight slides     | `Choices`      |
/// | Something comes or goes     | unfolds, folds away      | [Reveal]       |
/// | Something changes place     | glides to its new place  | [LiveColumn]   |
/// | One thing replaces another  | cross-fades in place     | [Swap]         |
/// | A number or word changes    | rolls up or down         | [Rolling]      |
/// | Progress is shown           | grows from nothing       | [Grow]         |
/// | A mistake or a problem      | the message shakes       | [Shake]        |
///
/// Nothing moves when the phone is set to reduce motion.
library;

import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// Milliseconds and curves shared by every movement.
abstract final class Pace {
  static const dip = 90, spring = 280;
  static const quick = 180, move = 280, mark = 420, grow = 650;

  /// Slides, folds and growing: quick to start, soft to stop.
  static const glide = Cubic(.3, .8, .3, 1);

  /// Pressing and marking: goes a touch too far, then settles.
  static const bounce = Curves.easeOutBack;
}

/// [normal] milliseconds, or no time at all when the person asked for less
/// motion.
Duration motion(BuildContext context, int normal) =>
    MediaQuery.disableAnimationsOf(context)
    ? Duration.zero
    : Duration(milliseconds: normal);

/// What the phone does in the hand, by kind of action.
abstract final class Feel {
  static void choose() => HapticFeedback.selectionClick();
  static void mark() => HapticFeedback.lightImpact();
  static void remove() => HapticFeedback.mediumImpact();
  static void reward() => HapticFeedback.successNotification();
  static void mistake() => HapticFeedback.errorNotification();
}

/// Moves [t] between 0 and 1, after an optional wait.
mixin _BackAndForth<T extends StatefulWidget>
    on State<T>, SingleTickerProviderStateMixin<T> {
  late final run = AnimationController(vsync: this);
  int _wait = 0, _length = 1;
  bool up = true;

  double get t {
    final gone = up ? run.value : 1 - run.value;
    final part = ((gone * (_wait + _length) - _wait) / _length).clamp(0.0, 1.0);
    return up ? part : 1 - part;
  }

  void go(bool on, int length, {int wait = 0}) {
    final time = motion(context, wait + length);
    up = on;
    _wait = wait;
    _length = length;
    final to = on ? 1.0 : 0.0;
    if (time == Duration.zero) {
      run.value = to;
    } else {
      run.animateTo(to, duration: time);
    }
  }

  @override
  void dispose() {
    run.dispose();
    super.dispose();
  }
}

/// Draws something that is marked or not. [builder] gets how full it is, which
/// goes a little over 1 on the way, and how far the burst around it has spread
/// (0 when there is none).
class Marked extends StatefulWidget {
  const Marked({
    super.key,
    required this.on,
    required this.builder,
    this.appearAfter,
  });
  final bool on;
  final Widget Function(BuildContext, double fill, double burst) builder;

  /// Marks itself this many milliseconds after it's first shown, instead of
  /// being there already.
  final int? appearAfter;

  @override
  State<Marked> createState() => _MarkedState();
}

class _MarkedState extends State<Marked>
    with SingleTickerProviderStateMixin, _BackAndForth {
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (!widget.on) {
      up = false;
    } else if (widget.appearAfter case final wait?) {
      go(true, Pace.mark, wait: wait);
    } else {
      run.value = 1;
    }
  }

  @override
  void didUpdateWidget(Marked old) {
    super.didUpdateWidget(old);
    if (old.on != widget.on) {
      go(widget.on, widget.on ? Pace.mark : Pace.quick);
    }
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: run,
    builder: (context, _) => up
        ? widget.builder(context, Pace.bounce.transform(t), t < 1 ? t : 0)
        : widget.builder(context, Curves.easeIn.transform(t), 0),
  );
}

/// Unfolds [child] when it arrives and folds it away when it becomes null.
class Reveal extends StatefulWidget {
  const Reveal({
    super.key,
    required this.child,
    this.appear = false,
    this.wait = 0,
    this.sideways = false,
    this.onGone,
  });
  final Widget? child;

  /// Unfold even when it's there from the start.
  final bool appear;
  final int wait;

  /// Makes room in a row instead of a column.
  final bool sideways;
  final VoidCallback? onGone;

  @override
  State<Reveal> createState() => _RevealState();
}

class _RevealState extends State<Reveal>
    with SingleTickerProviderStateMixin, _BackAndForth {
  late Widget? _last = widget.child;
  bool _started = false;

  @override
  void initState() {
    super.initState();
    run.addStatusListener((status) {
      if (status != AnimationStatus.dismissed || widget.child != null) return;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && widget.child == null) widget.onGone?.call();
      });
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (widget.child == null) return;
    if (widget.appear) {
      go(true, Pace.move, wait: widget.wait);
    } else {
      run.value = 1;
    }
  }

  @override
  void didUpdateWidget(Reveal old) {
    super.didUpdateWidget(old);
    final here = widget.child != null;
    if (here) _last = widget.child;
    if (here != (old.child != null)) go(here, Pace.move, wait: widget.wait);
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: run,
    builder: (context, _) {
      final leaving = widget.child == null;
      final shown = Pace.glide.transform(t);
      if (leaving && t == 0) return const SizedBox.shrink();
      return ClipRect(
        clipBehavior: t < 1 ? Clip.hardEdge : Clip.none,
        child: Align(
          alignment: Alignment.topCenter,
          heightFactor: widget.sideways ? null : shown,
          widthFactor: widget.sideways ? shown : null,
          child: Opacity(
            opacity: shown,
            child: SizedBox(
              width: widget.sideways ? null : double.infinity,
              child: _Out(leaving, _last!),
            ),
          ),
        ),
      );
    },
  );
}

/// On its way out: still seen, but no longer read aloud or tappable.
class _Out extends StatelessWidget {
  const _Out(this.out, this.child, {super.key});
  final bool out;
  final Widget child;

  @override
  Widget build(BuildContext context) => IgnorePointer(
    ignoring: out,
    child: ExcludeSemantics(excluding: out, child: child),
  );
}

/// A column whose rows unfold when they're added, fold away when they're
/// removed and glide when their order changes. Every row needs a key.
class LiveColumn extends StatefulWidget {
  const LiveColumn({super.key, required this.children, this.wait = 0});
  final List<Widget> children;

  /// Time for the page on top to move out of the way first.
  final int wait;

  @override
  State<LiveColumn> createState() => _LiveColumnState();
}

class _LiveColumnState extends State<LiveColumn>
    with SingleTickerProviderStateMixin {
  late final _glide = AnimationController(vsync: this, value: 1);

  /// How far each row was from its new place when the order last changed.
  var _from = <Key, double>{};

  /// The rows that pass the others. They fade on the way, so that no words are
  /// read through each other.
  var _passing = <Key>{};

  double _shift(Key key) =>
      (_from[key] ?? 0) * (1 - Pace.glide.transform(_glide.value));

  late var _rows = <Key, Widget?>{for (final w in widget.children) w.key!: w};
  late final _first = {..._rows.keys};

  @override
  void didUpdateWidget(LiveColumn old) {
    super.didUpdateWidget(old);
    final now = {for (final w in widget.children) w.key!: w};
    final order = [...now.keys];
    // What is leaving stays below the row it was under.
    Key? above;
    for (final key in _rows.keys) {
      if (!now.containsKey(key)) {
        order.insert(above == null ? 0 : order.indexOf(above) + 1, key);
      }
      above = key;
    }
    _move(order);
    _rows = {for (final key in order) key: now[key]};
  }

  /// Starts every row from where it's seen now, if [order] is a new one.
  void _move(List<Key> order) {
    final both = [
      for (final key in order)
        if (_rows.containsKey(key)) key,
    ];
    if (listEquals(both, [..._rows.keys])) return;
    final column = context.findRenderObject();
    if (column is! RenderFlex || !column.hasSize) return;
    final tops = <Key, double>{}, heights = <Key, double>{};
    var box = column.firstChild;
    for (final key in _rows.keys) {
      if (box == null) return;
      tops[key] = (box.parentData! as FlexParentData).offset.dy + _shift(key);
      heights[key] = box.size.height;
      box = column.childAfter(box);
    }
    _from = {};
    var top = 0.0;
    for (final key in both) {
      _from[key] = tops[key]! - top;
      top += heights[key]!;
    }
    final down = {...both.where((key) => _from[key]! < 0)};
    final up = {...both.where((key) => _from[key]! > 0)};
    _passing = down.length <= up.length ? down : up;
    final time = motion(context, Pace.mark);
    if (time == Duration.zero) {
      _glide.value = 1;
    } else {
      _glide
        ..duration = time
        ..forward(from: 0);
    }
  }

  @override
  void dispose() {
    _glide.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Column(
    children: [
      for (final MapEntry(:key, value: row) in _rows.entries)
        AnimatedBuilder(
          key: key,
          animation: _glide,
          builder: (context, child) => Transform.translate(
            offset: Offset(0, _shift(key)),
            child: Opacity(
              opacity: _passing.contains(key)
                  ? 1 - .95 * math.sin(math.pi * _glide.value)
                  : 1,
              child: child,
            ),
          ),
          child: Reveal(
            appear: !_first.contains(key),
            wait: widget.wait,
            onGone: () => setState(() {
              _rows.remove(key);
              _first.remove(key);
            }),
            child: row,
          ),
        ),
    ],
  );
}

/// Cross-fades when [id] changes, and glides to the new height.
class Swap extends StatefulWidget {
  const Swap({super.key, required this.id, required this.child});
  final Object? id;
  final Widget child;

  @override
  State<Swap> createState() => _SwapState();
}

class _SwapState extends State<Swap> with SingleTickerProviderStateMixin {
  late final _run = AnimationController(vsync: this, value: 1);
  final _box = GlobalKey();
  double _from = 0;

  @override
  void didUpdateWidget(Swap old) {
    super.didUpdateWidget(old);
    if (old.id == widget.id) return;
    _from = (_box.currentContext?.findRenderObject() as _Height?)?.shown ?? 0;
    final time = motion(context, Pace.move);
    if (time == Duration.zero) {
      _run.value = 1;
    } else {
      _run
        ..duration = time
        ..forward(from: 0);
    }
  }

  @override
  void dispose() {
    _run.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _run,
    builder: (context, child) => _Between(
      key: _box,
      from: _from,
      t: Pace.glide.transform(_run.value),
      child: child!,
    ),
    child: AnimatedSwitcher(
      duration: motion(context, Pace.move),
      switchInCurve: const Interval(.25, 1),
      switchOutCurve: const Interval(.5, 1),
      layoutBuilder: (now, before) => Stack(
        clipBehavior: Clip.none,
        fit: StackFit.passthrough,
        children: [
          for (final (child, out) in [
            for (final child in before) (child, true),
            if (now != null) (now, false),
          ])
            Positioned(
              key: child.key,
              left: out ? 0 : null,
              right: out ? 0 : null,
              top: out ? 0 : null,
              child: _Out(out, child),
            ),
        ],
      ),
      child: KeyedSubtree(key: ValueKey(widget.id), child: widget.child),
    ),
  );
}

/// As high as something between [from] and its child. Unlike AnimatedSize, it
/// keeps up with a child that's changing size itself.
class _Between extends SingleChildRenderObjectWidget {
  const _Between({
    super.key,
    required this.from,
    required this.t,
    required Widget super.child,
  });
  final double from, t;

  @override
  _Height createRenderObject(BuildContext context) => _Height(from, t);

  @override
  void updateRenderObject(BuildContext context, _Height box) =>
      box.set(from, t);
}

class _Height extends RenderProxyBox {
  _Height(this._from, this._t);
  double _from, _t;

  void set(double from, double t) {
    if (from == _from && t == _t) return;
    _from = from;
    _t = t;
    markNeedsLayout();
  }

  /// The height last laid out.
  double shown = 0;

  @override
  void performLayout() {
    child!.layout(constraints, parentUsesSize: true);
    final full = child!.size;
    size = _t >= 1
        ? full
        : constraints.constrain(
            Size(full.width, lerpDouble(_from, full.height, _t)!),
          );
    shown = size.height;
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    if (_t >= 1) {
      layer = null;
      return super.paint(context, offset);
    }
    layer = context.pushClipRect(
      needsCompositing,
      offset,
      // Only the height is cut, so a badge or burst can stick out sideways.
      Rect.fromLTRB(-40, 0, size.width + 40, size.height),
      super.paint,
      oldLayer: layer as ClipRectLayer?,
    );
  }
}

/// Rolls to a new number or word: up when it grows, down when it shrinks.
class Rolling extends StatefulWidget {
  const Rolling(
    this.text, {
    super.key,
    this.value,
    this.style,
    this.align = Alignment.center,
    this.textAlign,
  });
  const Rolling.number(int n, {super.key, this.style})
    : text = '$n',
      value = n,
      align = Alignment.center,
      textAlign = null;

  final String text;

  /// Decides the direction. Words without one roll up.
  final int? value;
  final TextStyle? style;
  final Alignment align;
  final TextAlign? textAlign;

  @override
  State<Rolling> createState() => _RollingState();
}

class _RollingState extends State<Rolling> {
  double _way = 1;

  @override
  void didUpdateWidget(Rolling old) {
    super.didUpdateWidget(old);
    if (old.text != widget.text) {
      _way = (widget.value ?? 0) < (old.value ?? 0) ? -1 : 1;
    }
  }

  @override
  Widget build(BuildContext context) => AnimatedSwitcher(
    duration: motion(context, Pace.move),
    layoutBuilder: (now, before) => Stack(
      clipBehavior: Clip.none,
      alignment: widget.align,
      children: [
        for (final child in before) _Out(true, child, key: child.key),
        if (now != null) _Out(false, now, key: now.key),
      ],
    ),
    transitionBuilder: (child, animation) {
      // Built again on every change, so both words travel the same way.
      final arriving = child.key == ValueKey(widget.text);
      return FadeTransition(
        // The old one is nearly gone before the new one shows, so they never
        // read as one blur.
        opacity: animation.drive(
          CurveTween(curve: Interval(arriving ? .25 : .6, arriving ? .8 : 1)),
        ),
        child: SlideTransition(
          position:
              Tween(
                    begin: Offset(0, .5 * (arriving ? _way : -_way)),
                    end: Offset.zero,
                  )
                  .chain(
                    CurveTween(
                      curve: arriving ? Pace.glide : Curves.easeIn.flipped,
                    ),
                  )
                  .animate(animation),
          child: child,
        ),
      );
    },
    child: Text(
      widget.text,
      key: ValueKey(widget.text),
      style: widget.style,
      textAlign: widget.textAlign,
    ),
  );
}

/// Progress that grows from nothing when it's first shown, and moves on from
/// where it is when it changes. [place] staggers things side by side.
class Grow extends StatelessWidget {
  const Grow({super.key, this.to = 1, this.place = 0, required this.builder});
  final double to;
  final int place;
  final Widget Function(BuildContext, double) builder;

  @override
  Widget build(BuildContext context) {
    final wait = place * 45, whole = Pace.grow + wait;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: to),
      duration: motion(context, whole),
      curve: Interval(wait / whole, 1, curve: Pace.glide),
      builder: (context, value, _) => builder(context, value),
    );
  }
}

/// Shakes its child, gently, each time [count] goes up.
class Shake extends StatefulWidget {
  const Shake({super.key, required this.count, required this.child});
  final int count;
  final Widget child;

  @override
  State<Shake> createState() => _ShakeState();
}

class _ShakeState extends State<Shake> with SingleTickerProviderStateMixin {
  late final _run = AnimationController(vsync: this, value: 1);

  @override
  void didUpdateWidget(Shake old) {
    super.didUpdateWidget(old);
    if (widget.count <= old.count) return;
    Feel.mistake();
    final time = motion(context, Pace.mark);
    if (time == Duration.zero) return;
    _run
      ..duration = time
      ..forward(from: 0);
  }

  @override
  void dispose() {
    _run.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _run,
    child: widget.child,
    builder: (context, child) => Transform.translate(
      offset: Offset(
        math.sin(_run.value * math.pi * 5) * 7 * (1 - _run.value),
        0,
      ),
      child: child,
    ),
  );
}

/// A message below a button or a field. Unfolds, and shakes for each problem.
class Notice extends StatelessWidget {
  const Notice(
    this.text, {
    super.key,
    this.problems = 0,
    this.padding = const EdgeInsets.only(top: 12),
    this.align = TextAlign.center,
  });
  final String? text;

  /// How many problems there have been so far.
  final int problems;
  final EdgeInsets padding;
  final TextAlign align;

  @override
  Widget build(BuildContext context) => Shake(
    count: problems,
    child: Reveal(
      child: text == null
          ? null
          : Padding(
              padding: padding,
              child: Semantics(
                liveRegion: true,
                child: Text(text!, textAlign: align),
              ),
            ),
    ),
  );
}
