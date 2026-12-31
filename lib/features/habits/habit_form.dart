import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/icons.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../friends/avatar.dart';
import '../friends/friend.dart';
import '../friends/friends_controller.dart';
import '../pro/pro_controller.dart';
import '../pro/pro_page.dart';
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
  late String? _pair = widget.friend?.pair;
  bool _deleting = false;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  void _save() {
    final name = _name.text.trim();
    if (name.isEmpty) return;
    if (widget.onCreate case final create?) {
      create(name, _icon);
      Navigator.of(context).pop();
      return;
    }
    final habits = ref.read(habitsProvider.notifier);
    final friends = ref.read(friendsProvider.notifier);
    // Read again, as the friendship may have ended while this page was open.
    final friend = ref
        .read(friendsProvider)
        .accepted
        .where((friend) => friend.pair == _pair)
        .firstOrNull;
    if (widget.habit case final habit?) {
      if (habit.partner != null) {
        friends.edit(habit.id, name: name, icon: _icon);
      } else if (friend != null) {
        friends.shareMine(friend, habit, name: name, icon: _icon);
      } else {
        habits.edit(habit.id, name: name, icon: _icon);
      }
    } else if (friend != null) {
      friends.share(friend, name: name, icon: _icon);
    } else {
      habits.add(name: name, icon: _icon);
    }
    Navigator.of(context).pop();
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

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    final isNew = widget.habit == null;
    final friends = ref.watch(friendsProvider);
    final mine = friends.profile?.name ?? 'You';
    return SubPage(
      title: isNew ? 'New habit' : 'Edit habit',
      children: [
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
        GridView.count(
          crossAxisCount: 6,
          mainAxisSpacing: 8,
          crossAxisSpacing: 8,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          children: [
            for (final MapEntry(:key, value: (icon, label))
                in habitIcons.entries)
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
                padding: const EdgeInsets.fromLTRB(4, 10, 4, 0),
                child: Muted(
                  isNew
                      ? 'Either of you can tick it, and it counts for both.'
                      : '${friends.nameOf(friend)} will be asked to join, and '
                            'can see its name and the days you did it. After '
                            'that, either of you can tick it for both.',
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
          const SizedBox(height: 8),
          AskFirst(
            asking: _deleting,
            button: BigButton(
              habit.partner == null ? 'Delete habit' : 'Stop sharing',
              quiet: true,
              onTap: () => setState(() => _deleting = true),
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
