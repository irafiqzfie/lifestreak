import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/clock.dart';
import '../../core/icons.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../habits/habit.dart';
import '../habits/habit_form.dart';
import '../habits/habits_controller.dart';
import '../habits/today_page.dart';
import '../reminders/reminder_controller.dart';
import '../reminders/reminder_service.dart';
import '../settings/settings_controller.dart';
import 'welcome_page.dart';

enum _Step { cover, pick, tryIt, remind }

/// What a new person sees first: the cover, picking habits, trying a tap, and
/// a reminder. Nothing is saved before the end, as the app opens Today as
/// soon as there is a habit.
class FirstSteps extends ConsumerStatefulWidget {
  const FirstSteps({super.key});

  /// Few enough to keep up, and never more than the free plan holds.
  static const most = 3;

  @override
  ConsumerState<FirstSteps> createState() => _FirstStepsState();
}

class _FirstStepsState extends ConsumerState<FirstSteps> {
  static const _times = {
    'Morning': TimeOfDay(hour: 8, minute: 0),
    'Midday': TimeOfDay(hour: 12, minute: 30),
    'Evening': TimeOfDay(hour: 20, minute: 0),
  };

  var _step = _Step.cover;
  final _ideas = [...habitIdeas];

  /// Places in [_ideas], in the order they were picked.
  final _picked = <int>[];
  int _tooMany = 0;

  bool _tried = false;

  TimeOfDay _time = _times['Evening']!;
  bool _busy = false, _refused = false;
  int _refusals = 0;

  /// No reminder step where reminders can't work, or where one is still set
  /// from before everything was erased.
  late final _steps = [
    _Step.pick,
    _Step.tryIt,
    if (ref.read(reminderServiceProvider) != null &&
        ref.read(remindersProvider).isEmpty)
      _Step.remind,
  ];

  void _go(int by) => setState(() {
    final to = _steps.indexOf(_step) + by;
    _step = to < 0 ? _Step.cover : _steps[to];
  });

  void _next() => _step == _steps.last ? _finish() : _go(1);

  void _finish() {
    // This page is gone as soon as the habits are there.
    final settings = ref.read(settingsProvider.notifier);
    final habits = ref.read(habitsProvider.notifier);
    if (_picked.isNotEmpty) habits.addAll([for (final i in _picked) _ideas[i]]);
    settings.setWelcomed(true);
  }

  bool _room() {
    if (_picked.length < FirstSteps.most) return true;
    setState(() => _tooMany++);
    return false;
  }

  void _pick(int i) {
    if (!_picked.contains(i) && !_room()) return;
    Feel.choose();
    setState(() {
      if (!_picked.remove(i)) _picked.add(i);
      _tried = false;
    });
  }

  void _write() {
    if (!_room()) return;
    HabitForm.open(
      context,
      onCreate: (name, icon) => setState(() {
        var at = _ideas.indexWhere(
          (idea) => idea.$1.toLowerCase() == name.toLowerCase(),
        );
        if (at < 0) {
          at = _ideas.length;
          _ideas.add((name, icon));
        } else {
          _ideas[at] = (name, icon);
        }
        if (!_picked.contains(at)) _picked.add(at);
        _tried = false;
      }),
    );
  }

  Future<void> _otherTime() async {
    final time = await showTimePicker(context: context, initialTime: _time);
    if (time != null && mounted) setState(() => _time = time);
  }

  Future<void> _remind() async {
    setState(() => _busy = true);
    var allowed = false;
    try {
      allowed = await ref.read(remindersProvider.notifier).add(_time);
    } catch (error) {
      debugPrint('The reminder could not be set: $error');
    }
    if (!mounted) return;
    if (allowed) return _finish();
    setState(() {
      _busy = false;
      _refused = true;
      _refusals++;
    });
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: _step == _Step.cover,
    onPopInvokedWithResult: (popped, _) {
      if (!popped && !_busy) _go(-1);
    },
    child: AnimatedSwitcher(
      duration: motion(context, Pace.move),
      child: KeyedSubtree(
        key: ValueKey(_step),
        child: switch (_step) {
          _Step.cover => WelcomePage(onStart: () => _go(1)),
          _Step.pick => _pickPage(),
          _Step.tryIt => _tryPage(),
          _Step.remind => _remindPage(),
        },
      ),
    ),
  );

  Widget _page({
    required String title,
    required String text,
    required List<Widget> children,
    required List<Widget> buttons,
  }) => _StepPage(
    at: _steps.indexOf(_step) + 1,
    of: _steps.length,
    onBack: _busy ? null : () => _go(-1),
    title: title,
    text: text,
    buttons: buttons,
    children: children,
  );

  Widget _pickPage() => _page(
    title: 'What do you want to do every day?',
    text: 'A few small habits are easier to keep. You can add more later.',
    buttons: [
      Shake(
        count: _tooMany,
        child: Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Semantics(
            liveRegion: true,
            child: Rolling(
              _picked.length == FirstSteps.most
                  ? 'That’s three, enough to start with'
                  : 'Pick up to three',
              value: _picked.length,
              style: TextStyle(color: Palette.of(context).muted),
            ),
          ),
        ),
      ),
      BigButton('Continue', onTap: _picked.isEmpty ? null : _next),
      BigButton('Skip for now', quiet: true, onTap: _finish),
    ],
    children: [
      Wrap(
        spacing: 10,
        runSpacing: 10,
        children: [
          for (final (i, (name, icon)) in _ideas.indexed)
            _chip(name, habitIcon(icon), _picked.contains(i), () => _pick(i)),
          _chip('Write my own', Ico.plus, null, _write),
        ],
      ),
    ],
  );

  Widget _chip(String name, Ico icon, bool? on, VoidCallback onTap) => Press(
    label: name,
    selected: on,
    onTap: onTap,
    child: ChoiceEdge(
      on: on ?? false,
      radius: 28,
      minHeight: 54,
      padding: const EdgeInsets.fromLTRB(12, 10, 16, 10),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          LineIcon(icon, size: 23),
          const SizedBox(width: 9),
          Flexible(
            child: Text(
              name,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    ),
  );

  Widget _tryPage() {
    final (name, icon) = _ideas[_picked.first];
    return _page(
      title: 'One tap when it’s done',
      text: 'Give it a try. This one doesn’t count yet.',
      buttons: [
        BigButton(
          _step == _steps.last ? 'Start today' : 'Continue',
          onTap: _next,
        ),
      ],
      children: [
        Panel(
          padding: const EdgeInsets.fromLTRB(18, 5, 14, 5),
          child: HabitRow(
            habit: Habit(
              id: 'try',
              name: name,
              icon: icon,
              created: ref.read(todayProvider),
            ),
            done: _tried,
            onTap: () {
              Feel.mark();
              setState(() => _tried = !_tried);
            },
          ),
        ),
        const SizedBox(height: 14),
        Panel(
          child: ExcludeSemantics(
            child: _MonthAhead(on: _tried, habits: _picked.length),
          ),
        ),
        const SizedBox(height: 14),
        Swap(
          id: _tried,
          child: Semantics(
            liveRegion: true,
            child: Text(
              _tried
                  ? 'Each day gets a square, and the more you do, the '
                        'stronger its colour. A month could look like this. Swipe '
                        'left from Today to see yours.'
                  : 'Your days will fill this grid, one square at a time.',
              textAlign: TextAlign.center,
            ),
          ),
        ),
      ],
    );
  }

  Widget _remindPage() {
    final other = !_times.containsValue(_time);
    return _page(
      title: 'Want a daily reminder?',
      text: 'One message a day, and none once your habits are done.',
      buttons: [
        Notice(
          _refused
              ? 'Your phone isn’t letting Lifestreak send reminders. You can '
                    'allow notifications in the phone’s settings, or go on '
                    'without.'
              : null,
          problems: _refusals,
          padding: const EdgeInsets.only(bottom: 14),
        ),
        BigButton(
          'Remind me at ${_time.format(context)}',
          onTap: _busy ? null : _remind,
        ),
        BigButton('Not now', quiet: true, onTap: _busy ? null : _finish),
      ],
      children: [
        for (final MapEntry(key: name, value: time) in _times.entries)
          _timeRow(name, time.format(context), _time == time, () {
            if (_time != time) Feel.choose();
            setState(() => _time = time);
          }),
        _timeRow(
          'Another time',
          other ? _time.format(context) : null,
          other,
          _otherTime,
        ),
      ],
    );
  }

  Widget _timeRow(String name, String? time, bool on, VoidCallback onTap) =>
      Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Press(
          label: time == null ? name : '$name, $time',
          selected: on,
          onTap: _busy ? null : onTap,
          child: ChoiceEdge(
            on: on,
            radius: 28,
            minHeight: 62,
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    name,
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                if (time == null)
                  const LineIcon(Ico.go, size: 20)
                else
                  Text(time, style: display(18)),
              ],
            ),
          ),
        ),
      );
}

/// One step: how far along it is, its title, and its buttons at the bottom.
class _StepPage extends StatelessWidget {
  const _StepPage({
    required this.at,
    required this.of,
    required this.onBack,
    required this.title,
    required this.text,
    required this.children,
    required this.buttons,
  });
  final int at, of;
  final VoidCallback? onBack;
  final String title, text;
  final List<Widget> children, buttons;

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: maxContentWidth),
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
                child: Row(
                  children: [
                    RoundButton(
                      icon: Ico.back,
                      label: 'Back',
                      onTap: () => onBack?.call(),
                    ),
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 28),
                        child: Semantics(
                          label: 'Step $at of $of',
                          child: _Along(at / of),
                        ),
                      ),
                    ),
                    const SizedBox(width: 48),
                  ],
                ),
              ),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(16, 26, 16, 16),
                  children: [
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Semantics(
                            container: true,
                            header: true,
                            child: Text(title, style: display(30)),
                          ),
                          const SizedBox(height: 8),
                          Text(text),
                        ],
                      ),
                    ),
                    const SizedBox(height: 22),
                    ...children,
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: buttons,
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

class _Along extends StatelessWidget {
  const _Along(this.part);
  final double part;

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(4),
    child: ColoredBox(
      color: Palette.of(context).idle,
      child: Grow(
        to: part,
        builder: (context, part) => Align(
          alignment: Alignment.centerLeft,
          heightFactor: 1,
          child: FractionallySizedBox(
            widthFactor: part,
            child: const DecoratedBox(
              decoration: BoxDecoration(
                color: Palette.green,
                borderRadius: BorderRadius.all(Radius.circular(4)),
              ),
              child: SizedBox(height: 8),
            ),
          ),
        ),
      ),
    ),
  );
}

/// Thirty empty days. After the first tick, today fills, and then a month that
/// could follow, with some lighter and some missed days.
class _MonthAhead extends StatelessWidget {
  const _MonthAhead({required this.on, required this.habits});
  final bool on;
  final int habits;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(end: on ? 1 : 0),
    duration: motion(context, on ? Pace.grow * 3 : Pace.quick),
    builder: (context, t, _) => AspectRatio(
      aspectRatio: 10 / 3,
      child: CustomPaint(
        painter: _MonthPainter(t, habits, Palette.of(context).greens),
      ),
    ),
  );
}

class _MonthPainter extends CustomPainter {
  const _MonthPainter(this.t, this.habits, this.ramp);
  final double t;
  final int habits;
  final List<Color> ramp;

  /// How much of each day gets done, in tenths.
  static const _days = [
    10, 10, 7, 10, 3, 10, 0, 7, 10, 10, //
    7, 3, 10, 10, 10, 7, 0, 10, 10, 7,
    10, 10, 3, 10, 10, 10, 7, 10, 10, 10,
  ];

  @override
  void paint(Canvas canvas, Size size) {
    const gap = 5.0;
    final cell = (size.width - gap * 9) / 10;
    for (final (i, tenths) in _days.indexed) {
      final full = Rect.fromLTWH(
        i % 10 * (cell + gap),
        i ~/ 10 * (cell + gap),
        cell,
        cell,
      );
      void square(double up, Color colour) => canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(
            center: full.center,
            width: cell * up,
            height: cell * up,
          ),
          Radius.circular(cell * .24),
        ),
        Paint()..color = colour,
      );
      square(1, ramp[0]);
      final done = (tenths / 10 * habits).round();
      // Today first, a short rest, then the days after it.
      final start = i == 0 ? 0.0 : .3 + .5 * i / _days.length;
      final up = Pace.bounce.transform(((t - start) / .2).clamp(0, 1));
      if (done > 0 && up > 0) square(up, ramp[shadeFor(done, habits)]);
    }
  }

  @override
  bool shouldRepaint(_MonthPainter old) =>
      old.t != t || old.habits != habits || old.ramp != ramp;
}
