import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/icons.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import 'reminder_controller.dart';
import 'reminder_service.dart';

/// The daily reminder in Settings. Hidden where reminders can't work.
class ReminderSection extends ConsumerStatefulWidget {
  const ReminderSection({super.key});

  @override
  ConsumerState<ReminderSection> createState() => _ReminderSectionState();
}

class _ReminderSectionState extends ConsumerState<ReminderSection> {
  bool _refused = false;

  Future<void> _switch(bool on) async {
    final reminder = ref.read(reminderProvider.notifier);
    if (on) {
      final allowed = await reminder.turnOn();
      if (mounted) setState(() => _refused = !allowed);
    } else {
      await reminder.turnOff();
    }
  }

  Future<void> _pick(TimeOfDay from) async {
    final time = await showTimePicker(context: context, initialTime: from);
    if (time != null) await ref.read(reminderProvider.notifier).setTime(time);
  }

  @override
  Widget build(BuildContext context) {
    if (ref.watch(reminderServiceProvider) == null) {
      return const SizedBox.shrink();
    }
    const strong = TextStyle(fontSize: 17, fontWeight: FontWeight.w700);
    final p = Palette.of(context);
    final time = ref.watch(reminderProvider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionTitle('Reminder'),
        Panel(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 4),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Press(
                label: 'Daily reminder',
                checked: time != null,
                onTap: () => _switch(time == null),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 56),
                  child: Row(
                    children: [
                      const Expanded(
                        child: Text('Daily reminder', style: strong),
                      ),
                      SwitchMark(on: time != null),
                    ],
                  ),
                ),
              ),
              if (time != null) ...[
                Press(
                  label: 'Time, ${time.format(context)}',
                  onTap: () => _pick(time),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: 56),
                    child: Row(
                      children: [
                        const Expanded(child: Text('Time', style: strong)),
                        Text(time.format(context), style: strong),
                        const SizedBox(width: 8),
                        LineIcon(Ico.go, size: 20, color: p.muted),
                      ],
                    ),
                  ),
                ),
                const Padding(
                  padding: EdgeInsets.only(bottom: 14),
                  child: Muted('Stays quiet once all your habits are done.'),
                ),
              ] else if (_refused)
                Padding(
                  padding: const EdgeInsets.only(bottom: 14),
                  child: Semantics(
                    liveRegion: true,
                    child: const Text(
                      'Your phone isn’t letting Lifestreak send reminders. '
                      'Allow notifications in the phone’s settings, then try '
                      'again.',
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
