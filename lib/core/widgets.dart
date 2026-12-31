import 'package:material_ui/material_ui.dart';

import 'icons.dart';
import 'theme.dart';

/// Phones are the target. Wider windows get a centred column.
const maxContentWidth = 460.0;

/// [normal], or no time at all when the person asked for less motion.
Duration motion(BuildContext context, int normal) =>
    MediaQuery.disableAnimationsOf(context)
    ? Duration.zero
    : Duration(milliseconds: normal);

/// Anything tappable. Shrinks slightly while held.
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

class _PressState extends State<Press> {
  bool _held = false, _focused = false;

  void _hold(bool value) => setState(() => _held = value);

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
          onTapDown: (_) => _hold(true),
          onTapUp: (_) => _hold(false),
          onTapCancel: () => _hold(false),
          child: AnimatedScale(
            scale: _held ? .96 : 1,
            duration: motion(context, 150),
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
    child: Container(
      width: 48,
      height: 48,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: on ?? false
            ? Palette.of(context).button
            : Palette.of(context).surface,
        shape: BoxShape.circle,
      ),
      child: LineIcon(
        icon,
        size: 23,
        color: on ?? false
            ? Palette.of(context).onButton
            : Palette.of(context).text,
      ),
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
        duration: motion(context, 200),
        opacity: onTap == null ? .4 : 1,
        child: Container(
          constraints: BoxConstraints(minHeight: quiet ? 52 : 60),
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
          decoration: BoxDecoration(
            color: quiet ? null : color ?? p.button,
            borderRadius: BorderRadius.circular(30),
          ),
          child: Text(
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

/// A row of choices where exactly one is on.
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
      child: Row(
        children: [
          for (final MapEntry(:key, value: name) in options.entries)
            Expanded(
              flex: fit ? name.length + 3 : 1,
              child: Press(
                onTap: () => onPick(key),
                label: name,
                selected: key == value,
                child: AnimatedContainer(
                  duration: motion(context, 200),
                  height: 44,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: key == value
                        ? p.selected
                        : p.selected.withValues(alpha: 0),
                    borderRadius: BorderRadius.circular(22),
                  ),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      name,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: key == value ? p.text : p.muted,
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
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
  });
  final String over, title;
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
                child: Text(title, style: display(28)),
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
  });
  final String text;
  final VoidCallback? onTap;
  final bool quiet;
  final Ico? icon;

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    final ink = quiet ? p.text : p.onButton;
    return Press(
      onTap: onTap,
      child: AnimatedOpacity(
        duration: motion(context, 200),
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
              if (icon case final icon?) ...[
                LineIcon(icon, size: 20, color: ink),
                const SizedBox(width: 8),
              ],
              Flexible(
                child: Text(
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
