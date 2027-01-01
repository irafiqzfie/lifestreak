import 'dart:convert';
import 'dart:ui';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';

/// Hands a file over to the person, to keep or send wherever they like.
abstract class Exporter {
  /// [from] is where the button is, as an iPad points at it. Returns a message
  /// if there's something to say.
  Future<String?> give(String name, String text, Rect from);
}

class PhoneExporter implements Exporter {
  const PhoneExporter();

  @override
  Future<String?> give(String name, String text, Rect from) async {
    await SharePlus.instance.share(
      ShareParams(
        files: [XFile.fromData(utf8.encode(text), mimeType: 'text/csv')],
        fileNameOverrides: [name],
        sharePositionOrigin: from,
      ),
    );
    return null;
  }
}

/// Replaced in the browser preview, which can't hand over files.
final exporterProvider = Provider<Exporter>((ref) => const PhoneExporter());
