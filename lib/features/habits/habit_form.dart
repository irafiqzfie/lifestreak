import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/icons.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../pro/pro_controller.dart';
import '../pro/pro_page.dart';
import 'habit.dart';
import 'habits_controller.dart';

/// Makes a new habit, or edits [habit].
class HabitForm extends ConsumerStatefulWidget {
  const HabitForm({super.key, this.habit});
  final Habit? habit;

  /// Opens the form, or the Pro page when no more free habits are left.
  static Future<void> open(BuildContext context, {Habit? habit}) {
    final app = ProviderScope.containerOf(context, listen: false);
    if (habit == null && !app.read(canAddHabitProvider)) {
      return ProPage.open(context);
    }
    return Navigator.of(context)
        .push(MaterialPageRoute<void>(builder: (_) => HabitForm(habit: habit)));
  }

  @override
  ConsumerState<HabitForm> createState() => _HabitFormState();
}

class _HabitFormState extends ConsumerState<HabitForm> {
  late final _name = TextEditingController(text: widget.habit?.name);
  late String _icon = widget.habit?.icon ?? habitIcons.keys.first;
  bool _deleting = false;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  void _save() {
    final name = _name.text.trim();
    if (name.isEmpty) return;
    final habits = ref.read(habitsProvider.notifier);
    if (widget.habit case final habit?) {
      habits.edit(habit.id, name: name, icon: _icon);
    } else {
      habits.add(name: name, icon: _icon);
    }
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    final isNew = widget.habit == null;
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
                onTap: () => setState(() => _icon = key),
                child: AnimatedContainer(
                  duration: motion(context, 200),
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
        const SizedBox(height: 28),
        ListenableBuilder(
          listenable: _name,
          builder: (context, _) => BigButton(
            isNew ? 'Create habit' : 'Save',
            onTap: _name.text.trim().isEmpty ? null : _save,
          ),
        ),
        if (widget.habit case final habit?) ...[
          const SizedBox(height: 8),
          if (!_deleting)
            BigButton(
              'Delete habit',
              quiet: true,
              onTap: () => setState(() => _deleting = true),
            )
          else
            Panel(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text('Delete ${habit.name}?', style: display(18)),
                  const SizedBox(height: 4),
                  const Muted(
                    'Its history goes too, so past scores will drop. '
                    'This can’t be undone.',
                    size: 15,
                  ),
                  const SizedBox(height: 14),
                  BigButton(
                    'Delete for good',
                    color: Palette.danger,
                    onTap: () {
                      ref.read(habitsProvider.notifier).delete(habit.id);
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
        ],
      ],
    );
  }
}
