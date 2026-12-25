import 'package:material_ui/material_ui.dart';

import '../../core/theme.dart';
import '../../core/widgets.dart';

const supportEmail = 'support@lifestreak.my';

enum LegalText {
  privacy('Privacy Policy', [
    (
      '',
      ['Last updated: December 28, 2025', 'Lifestreak respects your privacy.'],
    ),
    (
      'Information We Collect',
      [
        '• Email address (for authentication)',
        '• Habit data you create (habits, completion status, scores, streaks)',
        '• Friend relationships and aggregated progress data (if you use social features)',
        'We do not access your contacts, photos, location, or device data.',
      ],
    ),
    (
      'How We Use Data',
      [
        'We use your data only to:',
        '• Provide habit tracking features',
        '• Calculate scores, streaks, and statistics',
        '• Enable optional friend comparison features',
        '• Sync your data across devices',
        'We do not sell your personal data.',
      ],
    ),
    (
      'Sharing',
      [
        '• Friends can only see aggregated progress data.',
        '• Habit names and individual habit details are never shared.',
      ],
    ),
    (
      'Data Storage',
      ['Your data is stored securely using industry-standard services.'],
    ),
    (
      'Your Rights',
      [
        'You can delete your account and all associated data at any time from the app settings.',
      ],
    ),
    ('Contact', ['For questions or support:', supportEmail]),
  ]),
  terms('Terms of Service', [
    (
      '',
      [
        'Last updated: December 28, 2025',
        'By using Lifestreak, you agree to these Terms.',
      ],
    ),
    (
      'Use of the App',
      [
        'Lifestreak is a personal habit-tracking app.',
        'You agree to use it only for lawful purposes.',
      ],
    ),
    ('Accounts', ['You are responsible for activity under your account.']),
    (
      'Your Data',
      [
        'You retain ownership of your data.',
        'We process it only to provide app functionality, as described in the Privacy Policy.',
      ],
    ),
    (
      'Social Features',
      [
        'If you add friends:',
        '• Only aggregated progress is shared',
        '• No habit names or detailed logs are visible',
        '• You may remove friends at any time',
      ],
    ),
    (
      'Account Deletion',
      [
        'You may delete your account at any time.',
        'Deletion permanently removes your data.',
      ],
    ),
    ('Disclaimer', ['Lifestreak does not provide medical or health advice.']),
    ('Contact', ['Support:', supportEmail]),
  ]);

  const LegalText(this.title, this.sections);
  final String title;
  final List<(String, List<String>)> sections;
}

class LegalPage extends StatelessWidget {
  const LegalPage(this.text, {super.key});
  final LegalText text;

  static Future<void> open(BuildContext context, LegalText text) =>
      Navigator.of(context)
          .push(MaterialPageRoute<void>(builder: (_) => LegalPage(text)));

  @override
  Widget build(BuildContext context) => SubPage(
    title: text.title,
    children: [
      for (final (heading, lines) in text.sections) ...[
        if (heading.isNotEmpty) SectionTitle(heading),
        for (final line in lines)
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 0, 4, 6),
            child: SelectableText(
              line,
              style: TextStyle(color: Palette.of(context).text),
            ),
          ),
      ],
    ],
  );
}
