import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/icons.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../challenges/challenge_page.dart';
import '../moments/marks.dart';
import 'titles.dart';

/// Titles I've earned, to pick one to go by, and those still ahead.
class TitlesPage extends ConsumerWidget {
  const TitlesPage({super.key});

  /// Opens the page, and stops offering the new ones on Today.
  static Future<void> open(BuildContext context, WidgetRef ref) {
    final fresh = ref.read(newTitlesProvider);
    if (fresh.isNotEmpty) {
      ref.read(marksProvider.notifier).setSeenTitles([
        for (final title in fresh) title.name,
      ]);
    }
    return Navigator.of(context)
        .push(MaterialPageRoute<void>(builder: (_) => const TitlesPage()));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = Palette.of(context);
    final titles = ref.watch(titlesProvider);
    final worn = ref.watch(wornTitleProvider);
    final earned = [
      for (final t in titles)
        if (t.earned) t,
    ];
    // The closest ones first.
    final ahead = [
      for (final t in titles)
        if (!t.earned) t,
    ]..sort((a, b) => (b.have / b.title.need).compareTo(a.have / a.title.need));
    void wear(LifeTitle? title) =>
        ref.read(marksProvider.notifier).setTitle(title?.name);
    return SubPage(
      title: 'Titles',
      children: [
        const SizedBox(height: 6),
        Center(
          child: Container(
            width: 96,
            height: 96,
            alignment: Alignment.center,
            decoration: BoxDecoration(color: p.surface, shape: BoxShape.circle),
            child: Swap(
              id: worn,
              child: Center(
                child: LineIcon(worn?.picture ?? Ico.star, size: 42),
              ),
            ),
          ),
        ),
        const SizedBox(height: 14),
        Rolling(
          worn?.title ?? (earned.isEmpty ? 'No title yet' : 'No title picked'),
          textAlign: TextAlign.center,
          style: display(30),
        ),
        const SizedBox(height: 4),
        Muted(
          earned.isEmpty
              ? 'What you keep doing earns you a name.'
              : 'Pick the one you go by. Friends see it too.',
          size: 16,
          align: TextAlign.center,
        ),
        if (earned.isNotEmpty) ...[
          const SectionTitle('Earned'),
          for (final state in earned)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: PickRow(
                on: state.title == worn,
                icon: state.title.picture,
                title: state.title.title,
                note: state.how,
                onTap: () => wear(state.title),
              ),
            ),
          Reveal(
            child: worn == null
                ? null
                : BigButton(
                    'Go without a title',
                    quiet: true,
                    onTap: () => wear(null),
                  ),
          ),
        ],
        if (ahead.isNotEmpty) ...[
          const SectionTitle('Still ahead'),
          Panel(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 6),
            child: Column(
              children: [
                for (final state in ahead)
                  MergeSemantics(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 11),
                      child: Row(
                        children: [
                          LineIcon(state.title.picture, size: 25),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  state.title.title,
                                  style: const TextStyle(
                                    fontSize: 17,
                                    height: 1.25,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                Muted(state.how),
                                const SizedBox(height: 7),
                                Meter(state.have / state.title.need),
                              ],
                            ),
                          ),
                          const SizedBox(width: 14),
                          Text(
                            '${state.have}/${state.title.need}',
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}
