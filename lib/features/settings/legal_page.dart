import 'package:material_ui/material_ui.dart';

import '../../core/theme.dart';
import '../../core/widgets.dart';

const supportEmail = 'support@lifestreak.my';

enum LegalText {
  privacy('Privacy Policy', [
    (
      '',
      [
        'Last updated: 26 December 2026',
        'Lifestreak keeps as little about you as it can. There are no ads and '
            'no tracking, and your data is never sold.',
      ],
    ),
    (
      'Without an account',
      ['Your habits and their history stay on your device. We can’t see them.'],
    ),
    (
      'With an account',
      [
        'An account is optional. If you make one, we keep:',
        '• Your email address, to sign you in',
        '• Your habits and the days you did them, to keep them the same on '
            'your devices',
        'Google Firebase stores this for us, and your habits are kept in '
            'Singapore. Google also handles your password, which we never see, '
            'and technical details such as your IP address, to keep accounts '
            'safe.',
      ],
    ),
    (
      'Reminders',
      ['Your phone sends the reminders itself. Their times stay on it.'],
    ),
    (
      'Lifestreak Pro',
      [
        'Apple or Google takes the payment. We never see your card or your '
            'name, only whether Pro is active.',
      ],
    ),
    (
      'Deleting your data',
      [
        '• Erase everything in Settings deletes your habits.',
        '• Delete account in Settings deletes your account and everything '
            'kept with it.',
      ],
    ),
    ('Contact', ['For questions or support:', supportEmail]),
  ]),
  terms('Terms of Service', [
    (
      '',
      [
        'Last updated: 26 December 2026',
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
    (
      'Accounts',
      [
        'You are responsible for activity under your account, and for keeping '
            'your password safe.',
      ],
    ),
    (
      'Lifestreak Pro',
      [
        'Lifestreak is free for up to 3 habits and 1 reminder. Lifestreak Pro '
            'is a yearly subscription for unlimited habits and more reminders.',
        '• You see the price before you buy. It is charged to your App Store '
            'or Google Play account.',
        '• It renews every year until you cancel. You can cancel in your App '
            'Store or Google Play settings, at least 24 hours before it renews.',
        '• Refunds are handled by the store you bought it from.',
        '• If Pro ends, you keep the habits and reminders you already have.',
      ],
    ),
    (
      'Your Data',
      [
        'You retain ownership of your data.',
        'We process it only to provide the app, as described in the Privacy '
            'Policy.',
        'You may delete your data and your account at any time. Deletion is '
            'permanent.',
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
