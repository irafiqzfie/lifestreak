import 'package:material_ui/material_ui.dart';

import '../../core/theme.dart';
import '../../core/widgets.dart';

/// A few numbers side by side, each with its name below.
class Figures extends StatelessWidget {
  const Figures(this.numbers, {super.key});
  final Map<String, int> numbers;

  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      for (final MapEntry(key: name, value: n) in numbers.entries)
        Expanded(
          child: MergeSemantics(
            child: Column(
              children: [
                Text('$n', style: display(28, height: 1.1)),
                Muted(name, align: TextAlign.center),
              ],
            ),
          ),
        ),
    ],
  );
}
