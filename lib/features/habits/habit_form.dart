import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/clock.dart';
import '../../core/day.dart';
import '../../core/icons.dart';
import '../../core/plan.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../friends/avatar.dart';
import '../friends/friend.dart';
import '../friends/friends_controller.dart';
import '../moments/marks.dart';
import '../pro/pro_controller.dart';
import '../pro/pro_page.dart';
import '../reminders/reminder_controller.dart';
import '../reminders/reminder_service.dart';
import '../settings/settings_controller.dart';
import 'habit.dart';
import 'habits_controller.dart';

/// Makes a new habit, or edits [habit].
class HabitForm extends ConsumerStatefulWidget {
  const HabitForm({super.key, this.habit, this.friend, this.onCreate});
  final Habit? habit;

  /// Who a new habit is shared with to begin with.
  final Friend? friend;

  /// Gets the name and icon of a new habit, instead of it being saved here.
  final void Function(String name, String icon)? onCreate;

  /// Opens the form, or the Pro page when no more free habits are left.
  static Future<void> open(
    BuildContext context, {
    Habit? habit,
    Friend? friend,
    void Function(String name, String icon)? onCreate,
  }) {
    final app = ProviderScope.containerOf(context, listen: false);
    if (habit == null && !app.read(canAddHabitProvider)) {
      return ProPage.open(context);
    }
    return Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) =>
            HabitForm(habit: habit, friend: friend, onCreate: onCreate),
      ),
    );
  }

  @override
  ConsumerState<HabitForm> createState() => _HabitFormState();
}

class _HabitFormState extends ConsumerState<HabitForm> {
  late final _name = TextEditingController(text: widget.habit?.name);
  late String _icon = widget.habit?.icon ?? habitIcons.keys.first;
  // An icon from further down has to be in sight when its habit is opened.
  late bool _allIcons = habitIcons.keys.skip(firstIcons).contains(_icon);
  late String? _pair = widget.friend?.pair;
  late int _days = widget.habit?.plan.days ?? HabitPlan.all;
  late TimeOfDay? _remind = ref.read(habitRemindersProvider)[widget.habit?.id];

  /// Whether we each tick our own. Null until picked.
  bool? _apart;
  bool _deleting = false, _refused = false;
  int _refusals = 0;
  final _question = GlobalKey();

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  /// Saves, and pauses the habit or starts it again when [pause] is given.
  Future<void> _save({bool? pause}) async {
    final name = _name.text.trim();
    if (name.isEmpty) return;
    if (widget.onCreate case final create?) {
      create(name, _icon);
      Navigator.of(context).pop();
      return;
    }
    final habits = ref.read(habitsProvider.notifier);
    final friends = ref.read(friendsProvider.notifier);
    final marks = ref.read(marksProvider.notifier);
    final reminders = ref.read(habitRemindersProvider.notifier);
    final today = ref.read(todayProvider);
    // Read again, as the friendship may have ended while this page was open.
    final friend = ref
        .read(friendsProvider)
        .accepted
        .where((friend) => friend.pair == _pair)
        .firstOrNull;
    Navigator.of(context).pop();
    final String id;
    if (widget.habit case final habit?) {
      var plan = habit.plan;
      if (_days != plan.days) {
        // On its first day there is no past to keep as it was.
        plan = habit.created == today && !plan.isPaused
            ? HabitPlan.of(_days)
            : plan.withDays(_days, today);
      }
      if (pause != null) {
        plan = pause ? plan.pausedFrom(today) : plan.resumedFrom(today);
      }
      await marks.setPlan(habit.id, plan);
      if (habit.partner != null) {
        await friends.edit(habit.id, name: name, icon: _icon, apart: _apart);
        id = habit.id;
      } else if (friend != null) {
        id = await friends.shareMine(
          friend,
          habit,
          name: name,
          icon: _icon,
          apart: _apart ?? false,
        );
      } else {
        await habits.edit(habit.id, name: name, icon: _icon);
        id = habit.id;
      }
    } else if (friend != null) {
      id = await friends.share(
        friend,
        name: name,
        icon: _icon,
        days: _days,
        apart: _apart ?? false,
      );
    } else {
      id = await habits.add(name: name, icon: _icon, days: _days);
    }
    await reminders.set(id, _remind);
  }

  void _pickDay(int weekday) {
    final days = _days ^ HabitPlan.bit(weekday);
    // A habit without any day would never come up. Pausing is for that.
    if (days == 0) return Feel.mistake();
    Feel.choose();
    setState(() => _days = days);
  }

  Widget _daysRow() {
    final p = Palette.of(context);
    final sunday = ref.watch(
      settingsProvider.select((s) => s.weekStartsSunday),
    );
    return Row(
      children: [
        for (var i = 0; i < 7; i++)
          if (sunday ? (i + 6) % 7 + 1 : i + 1 case final weekday)
            Expanded(
              child: Press(
                label: weekdayNames[weekday - 1],
                checked: _days & HabitPlan.bit(weekday) != 0,
                onTap: () => _pickDay(weekday),
                child: Center(
                  child: Marked(
                    on: _days & HabitPlan.bit(weekday) != 0,
                    builder: (context, fill, _) => Container(
                      width: 44,
                      height: 44,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: p.surface,
                        shape: BoxShape.circle,
                      ),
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
                              child: const SizedBox.square(dimension: 44),
                            ),
                          ),
                          Text(
                            weekdayNames[weekday - 1].substring(0, 1),
                            textScaler: TextScaler.noScaling,
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              color: Color.lerp(
                                p.muted,
                                p.onButton,
                                fill.clamp(0, 1),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
      ],
    );
  }

  Future<void> _pickTime() async {
    final had = ref.read(habitRemindersProvider)[widget.habit?.id] != null;
    if (_remind == null && !had && !ref.read(canAddReminderProvider)) {
      return ProPage.open(context);
    }
    final time = await showTimePicker(
      context: context,
      initialTime: _remind ?? const TimeOfDay(hour: 20, minute: 0),
    );
    if (time == null || !mounted) return;
    var allowed = false;
    try {
      allowed = await ref.read(reminderServiceProvider)!.allow();
    } catch (error) {
      debugPrint('Reminders could not be allowed: $error');
    }
    if (!mounted) return;
    setState(() {
      _refused = !allowed;
      if (allowed) _remind = time;
      if (_refused) _refusals++;
    });
  }

  Widget _reminder() {
    const strong = TextStyle(fontSize: 17, fontWeight: FontWeight.w700);
    final had = ref.watch(habitRemindersProvider)[widget.habit?.id] != null;
    final full =
        !had &&
        ref.watch(reminderCountProvider) >= RemindersController.mostInAll;
    final time = _remind?.format(context);
    return Panel(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (full)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 14),
              child: Muted(
                'You have ${RemindersController.mostInAll} reminders, which '
                'is the most there can be.',
              ),
            )
          else
            Row(
              children: [
                Expanded(
                  child: Press(
                    label: time == null
                        ? 'Remind me of this'
                        : 'Reminder at $time, change',
                    onTap: _pickTime,
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(minHeight: 56),
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: Rolling(
                          time == null ? 'Remind me of this' : 'At $time',
                          align: Alignment.centerLeft,
                          style: strong,
                        ),
                      ),
                    ),
                  ),
                ),
                Press(
                  label: time == null ? 'Add a time' : 'Remove the reminder',
                  onTap: time == null
                      ? _pickTime
                      : () {
                          Feel.remove();
                          setState(() => _remind = null);
                        },
                  child: SizedBox(
                    width: 44,
                    height: 56,
                    child: Center(
                      child: LineIcon(
                        time == null ? Ico.plus : Ico.close,
                        size: 20,
                        weight: time == null ? 2.4 : 1.9,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          Notice(
            _refused
                ? 'Your phone isn’t letting Lifestreak send reminders. Allow '
                      'notifications in the phone’s settings, then try again.'
                : null,
            problems: _refusals,
            padding: const EdgeInsets.only(bottom: 14),
            align: TextAlign.start,
          ),
          Reveal(
            child: _remind == null
                ? null
                : const Padding(
                    padding: EdgeInsets.only(bottom: 14),
                    child: Muted(
                      'The message says the habit’s name. Quiet on rest days '
                      'and once it’s done.',
                    ),
                  ),
          ),
        ],
      ),
    );
  }

  Widget _who(String? pair, String name, List<Widget> faces) {
    final on = _pair == pair;
    return Press(
      label: name,
      selected: on,
      onTap: () {
        if (!on) Feel.choose();
        setState(() => _pair = pair);
      },
      child: ChoiceEdge(
        on: on,
        radius: 32,
        padding: const EdgeInsets.fromLTRB(8, 8, 18, 8),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            ...faces,
            const SizedBox(width: 10),
            Flexible(
              child: Text(
                name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Whether one tick counts for both, or we each tick our own. [before] is how
  /// a habit that is already shared counts today.
  Widget _counting(String partner, {bool? before}) {
    final apart = _apart ?? before ?? false;
    Widget choice(String text, bool value) => Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Press(
        label: text,
        selected: apart == value,
        onTap: () {
          if (apart != value) Feel.choose();
          setState(() => _apart = value);
        },
        child: ChoiceEdge(
          on: apart == value,
          radius: 24,
          minHeight: 56,
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
          child: Align(
            alignment: Alignment.centerLeft,
            heightFactor: 1,
            child: Text(
              text,
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
        ),
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionTitle('How does it count?'),
        choice('One tick counts for both', false),
        choice('We each tick our own', true),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Muted(
            [
              apart
                  ? 'You and $partner see each other’s ticks, and each score '
                        'only your own.'
                  : 'Either of you can tick it, and you both score.',
              if (before != null && apart != before)
                'This changes for both of you from today. Earlier days stay '
                    'as they are.',
            ].join(' '),
          ),
        ),
      ],
    );
  }

  /// Asks at the bottom of the page, and brings the whole question into sight.
  Future<void> _askToDelete() async {
    setState(() => _deleting = true);
    final unfolding = motion(context, Pace.move);
    if (unfolding > Duration.zero) await Future<void>.delayed(unfolding);
    await WidgetsBinding.instance.endOfFrame;
    final question = _question.currentContext;
    if (!mounted || question == null || !question.mounted) return;
    await Scrollable.ensureVisible(
      question,
      duration: unfolding,
      curve: Pace.glide,
      alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
    );
  }

  Widget _iconGrid(Iterable<MapEntry<String, (Ico, String)>> icons) {
    final p = Palette.of(context);
    return GridView.count(
      crossAxisCount: 6,
      mainAxisSpacing: 8,
      crossAxisSpacing: 8,
      shrinkWrap: true,
      padding: EdgeInsets.zero,
      physics: const NeverScrollableScrollPhysics(),
      children: [
        for (final MapEntry(:key, value: (icon, label)) in icons)
          Press(
            label: '$label icon',
            selected: key == _icon,
            onTap: () {
              if (key != _icon) Feel.choose();
              setState(() => _icon = key);
            },
            child: AnimatedContainer(
              duration: motion(context, Pace.move),
              curve: Pace.glide,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: key == _icon ? p.button : p.surface,
              ),
              child: LineIcon(
                icon,
                size: 24,
                color: key == _icon ? p.onButton : p.text,
              ),
            ),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    final isNew = widget.habit == null;
    final plan = widget.habit?.plan ?? HabitPlan.everyDay;
    final friends = ref.watch(friendsProvider);
    final mine = friends.profile?.name ?? 'You';
    return SubPage(
      title: isNew ? 'New habit' : 'Edit habit',
      children: [
        if (plan.pausedSince case final since?)
          Padding(
            padding: const EdgeInsets.only(bottom: 14),
            child: Panel(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text('Paused since ${since.short}', style: display(18)),
                  const SizedBox(height: 2),
                  const Muted(
                    'Its streak and history are waiting for you.',
                    size: 15,
                  ),
                  const SizedBox(height: 14),
                  SmallButton(
                    'Start again',
                    onTap: () {
                      Feel.mark();
                      _save(pause: false);
                    },
                  ),
                ],
              ),
            ),
          ),
        const Padding(
          padding: EdgeInsets.fromLTRB(4, 8, 4, 0),
          child: Muted('What will you do?', size: 15),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Semantics(
            label: 'Habit name',
            child: TextField(
              controller: _name,
              autofocus: isNew,
              maxLength: 40,
              textCapitalization: TextCapitalization.sentences,
              textInputAction: TextInputAction.done,
              onSubmitted: (_) => _save(),
              style: display(28, color: p.text),
              decoration: InputDecoration(
                counterText: '',
                hintText: 'Drink water',
                hintStyle: display(28, color: p.ring),
                enabledBorder: UnderlineInputBorder(
                  borderSide: BorderSide(color: p.text, width: 2.5),
                ),
                focusedBorder: UnderlineInputBorder(
                  borderSide: BorderSide(color: p.text, width: 2.5),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 20),
        _iconGrid(habitIcons.entries.take(firstIcons)),
        Reveal(
          child: _allIcons
              ? Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: _iconGrid(habitIcons.entries.skip(firstIcons)),
                )
              : null,
        ),
        Reveal(
          child: _allIcons
              ? null
              : Padding(
                  padding: const EdgeInsets.only(top: 14),
                  child: SmallButton(
                    'More icons',
                    quiet: true,
                    onTap: () => setState(() => _allIcons = true),
                  ),
                ),
        ),
        // Someone's very first habits stay simple.
        if (widget.onCreate == null) ...[
          const SectionTitle('Which days?'),
          _daysRow(),
          const SizedBox(height: 10),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Rolling(
              '${describeDays(_days)}'
              '${_days == HabitPlan.all ? '' : '. Rest days never break a streak.'}',
              align: Alignment.centerLeft,
              style: TextStyle(fontSize: 14, color: p.muted),
            ),
          ),
          if (widget.habit?.partner case final partner?)
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 4, 4, 0),
              child: Muted('These are your days. $partner picks their own.'),
            ),
          if (ref.watch(reminderServiceProvider) != null) ...[
            const SectionTitle('Reminder'),
            _reminder(),
          ],
        ],
        if (widget.habit?.partner case final partner?)
          if (friends.shared[widget.habit!.id] case final shared?)
            _counting(
              partner,
              before: shared.isApart(ref.watch(todayProvider)),
            ),
        if (widget.habit?.partner == null &&
            friends.active &&
            friends.accepted.isNotEmpty) ...[
          const SectionTitle('Who’s in?'),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              _who(null, 'Just me', [Avatar(mine, size: 40)]),
              for (final friend in friends.accepted)
                _who(friend.pair, 'Me and ${friends.nameOf(friend)}', [
                  Avatar(mine, size: 40),
                  Avatar(friends.nameOf(friend), id: friend.id, size: 40),
                ]),
            ],
          ),
          Reveal(
            child: switch (friends.accepted
                .where((f) => f.pair == _pair)
                .firstOrNull) {
              null => null,
              final friend => Padding(
                padding: EdgeInsets.only(top: isNew ? 0 : 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (!isNew)
                      Muted(
                        '${friends.nameOf(friend)} will be asked to join, and '
                        'can see its name and the days you did it.',
                      ),
                    _counting(friends.nameOf(friend)),
                  ],
                ),
              ),
            },
          ),
        ],
        const SizedBox(height: 28),
        ListenableBuilder(
          listenable: _name,
          builder: (context, _) => BigButton(
            widget.onCreate != null
                ? 'Add habit'
                : isNew
                ? 'Create habit'
                : 'Save',
            onTap: _name.text.trim().isEmpty ? null : _save,
          ),
        ),
        if (widget.habit case final habit?) ...[
          if (!plan.isPaused) ...[
            const SizedBox(height: 8),
            BigButton(
              'Pause habit',
              quiet: true,
              onTap: () {
                Feel.choose();
                _save(pause: true);
              },
            ),
            const Muted(
              'A pause keeps its history and its streak.',
              align: TextAlign.center,
            ),
          ],
          const SizedBox(height: 8),
          AskFirst(
            key: _question,
            asking: _deleting,
            button: BigButton(
              habit.partner == null ? 'Delete habit' : 'Stop sharing',
              quiet: true,
              onTap: _askToDelete,
            ),
            question: Panel(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    habit.partner == null
                        ? 'Delete ${habit.name}?'
                        : 'Stop sharing ${habit.name}?',
                    style: display(18),
                  ),
                  const SizedBox(height: 4),
                  Muted(
                    habit.partner == null
                        ? 'Its history goes too, so past scores will drop. '
                              'This can’t be undone.'
                        : 'It leaves your list with its history, so past '
                              'scores will drop. ${habit.partner} keeps it. '
                              'This can’t be undone.',
                    size: 15,
                  ),
                  const SizedBox(height: 14),
                  BigButton(
                    habit.partner == null ? 'Delete for good' : 'Stop sharing',
                    color: Palette.danger,
                    onTap: () {
                      Feel.remove();
                      habit.partner == null
                          ? ref.read(habitsProvider.notifier).delete(habit.id)
                          : ref.read(friendsProvider.notifier).leave(habit.id);
                      Navigator.of(context).pop();
                    },
                  ),
                  BigButton(
                    'Keep it',
                    quiet: true,
                    onTap: () => setState(() => _deleting = false),
                  ),
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }
}
