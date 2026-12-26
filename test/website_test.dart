import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:lifestreak/features/settings/legal_page.dart';

/// The App Store needs these texts on the web too, in `docs`.
void main() {
  for (final text in LegalText.values) {
    test('${text.title} says the same on the web', () {
      final page = File('docs/${text.name}.html').readAsStringSync();
      final words = [
        for (final match in RegExp(
          r'<(h1|h2|p|li)>(.*?)</\1>',
        ).allMatches(page))
          match[2]!.replaceAll(RegExp('<[^>]*>'), '').replaceAll('&amp;', '&'),
      ];
      expect(words, [
        text.title,
        for (final (heading, lines) in text.sections) ...[
          if (heading.isNotEmpty) heading,
          for (final line in lines) line.replaceFirst('• ', ''),
        ],
      ]);
    });
  }
}
