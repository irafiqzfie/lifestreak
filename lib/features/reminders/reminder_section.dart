import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/icons.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../habits/habit_form.dart';
import '../habits/habits_controller.dart';
import '../pro/pro_controller.dart';
import '../pro/pro_page.dart';
import 'reminder_controller.dart';
import 'reminder_service.dart';

/// The daily reminders in Settings. Hidden where reminders can't work.
class ReminderSection extends ConsumerStatefulWidget {
  const ReminderSection({super.key});

  @override
  ConsumerState<ReminderSection> createState() => _ReminderSectionState();
}

class _ReminderSectionState extends ConsumerState<ReminderSection> {
  bool _refused = false;
  int _refusals = 0;

  Future<TimeOfDay?> _pick(TimeOfDay from) =>
      showTimePicker(context: context, initialTime: from);

  Future<void> _add() async {
    if (!ref.read(canAddReminderProvider)) return ProPage.open(context);
    final time = await _pick(const TimeOfDay(hour: 20, minute: 0));
    if (time == null || !mounted) return;
    final allowed = await ref.read(remindersProvider.notifier).add(time);
    if (!mounted) return;
    setState(() {
      _refused = !allowed;
      if (_refused) _refusals++;
    });
  }

  Future<void> _move(TimeOfDay from) async {
    final to = await _pick(from);
    if (to != null) await ref.read(remindersProvider.notifier).move(from, to);
  }

  @override
  Widget build(BuildContext context) {
    if (ref.watch(reminderServiceProvider) == null) {
      return const SizedBox.shrink();
    }
    const strong = TextStyle(fontSize: 17, fontWeight: FontWeight.w700);
    const height = BoxConstraints(minHeight: 56);
    final p = Palette.of(context);
    final times = ref.watch(remindersProvider);
    final own = ref.watch(habitRemindersProvider);
    final habits = ref.watch(allHabitsProvider).habits;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionTitle('Reminders'),
        Panel(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 4),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              LiveColumn(
                children: [
                  for (final time in times)
                    Row(
                      key: ValueKey(time),
                      children: [
                        Expanded(
                          child: Press(
                            label:
                                'Every day at ${time.format(context)}, change',
                            onTap: () => _move(time),
                            child: ConstrainedBox(
                              constraints: height,
                              child: Align(
                                alignment: Alignment.centerLeft,
                                child: Text(
                                  'Every day at ${time.format(context)}',
                                  style: strong,
                                ),
                              ),
                            ),
                          ),
                        ),
                        Press(
                          label: 'Remove the ${time.format(context)} reminder',
                          onTap: () {
                            Feel.remove();
                            ref.read(remindersProvider.notifier).remove(time);
                          },
                          child: SizedBox(
                            width: 44,
                            height: 56,
                            child: Center(
                              child: LineIcon(
                                Ico.close,
                                size: 20,
                                color: p.muted,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                ],
              ),
              Reveal(
                child:
                    times.length >= RemindersController.most ||
                        ref.watch(reminderCountProvider) >=
                            RemindersController.mostInAll
                    ? null
                    : Press(
                        label: 'Add a reminder',
                        onTap: _add,
                        child: ConstrainedBox(
                          constraints: height,
                          child: const Row(
                            children: [
                              Expanded(
                                child: Text('Add a reminder', style: strong),
                              ),
                              SizedBox(
                                width: 44,
                                child: Center(
                                  child: LineIcon(
                                    Ico.plus,
                                    size: 20,
                                    weight: 2.4,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
              ),
              for (final habit in habits)
                if (own[habit.id] case final time?)
                  Press(
                    label: '${habit.name} at ${time.format(context)}, change',
                    onTap: () => HabitForm.open(context, habit: habit),
                    child: ConstrainedBox(
                      constraints: height,
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              '${habit.name} at ${time.format(context)}',
                              style: strong,
                            ),
                          ),
                          SizedBox(
                            width: 44,
                            child: Center(
                              child: LineIcon(Ico.go, size: 20, color: p.muted),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
              Notice(
                _refused
                    ? 'Your phone isn’t letting Lifestreak send reminders. '
                          'Allow notifications in the phone’s settings, then '
                          'try again.'
                    : null,
                problems: _refusals,
                padding: const EdgeInsets.only(bottom: 14),
                align: TextAlign.start,
              ),
              Reveal(
                child: _refused
                    ? null
                    : Padding(
                        padding: const EdgeInsets.only(bottom: 14),
                        child: Muted(
                          times.isEmpty
                              ? 'A habit can also have a reminder of its own. '
                                    'Hold it on Today to set one.'
                              : 'Quiet once all your habits are done.',
                        ),
                      ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
