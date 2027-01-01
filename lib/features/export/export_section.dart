import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/clock.dart';
import '../../core/widgets.dart';
import '../habits/habits_controller.dart';
import '../moments/marks.dart';
import '../pro/pro_controller.dart';
import '../pro/pro_page.dart';
import 'exporter.dart';
import 'table.dart';

/// In Settings: takes the habits and their history out of the app.
class ExportSection extends ConsumerStatefulWidget {
  const ExportSection({super.key});

  @override
  ConsumerState<ExportSection> createState() => _ExportSectionState();
}

class _ExportSectionState extends ConsumerState<ExportSection> {
  bool _busy = false;
  String? _message;
  int _problems = 0;

  Future<void> _export() async {
    if (_busy) return;
    if (!ref.read(canExportProvider)) return ProPage.open(context);
    _busy = true;
    final box = context.findRenderObject()! as RenderBox;
    String? message;
    try {
      message = await ref
          .read(exporterProvider)
          .give(
            'lifestreak-${ref.read(todayProvider).key}.csv',
            habitTable(
              ref.read(allHabitsProvider),
              ref.read(progressProvider),
              ref.read(marksProvider).meaningful,
            ),
            box.localToGlobal(Offset.zero) & box.size,
          );
    } catch (error) {
      debugPrint('Exporting failed: $error');
      message = 'That didn’t work. Please try again.';
      _problems++;
    }
    _busy = false;
    if (mounted) setState(() => _message = message);
  }

  @override
  Widget build(BuildContext context) {
    if (ref.watch(allHabitsProvider.select((s) => s.habits.isEmpty))) {
      return const SizedBox.shrink();
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionTitle('Your data'),
        Panel(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 4),
          child: MoreRow(
            name: 'Export your habits',
            note: ref.watch(canExportProvider)
                ? 'A spreadsheet with every day'
                : 'A spreadsheet with every day, with Pro',
            onTap: _export,
          ),
        ),
        Notice(_message, problems: _problems),
      ],
    );
  }
}
