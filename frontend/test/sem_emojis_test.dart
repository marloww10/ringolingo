import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Os textos do app não usam emojis: ícones e imagens ficam nas telas.
void main() {
  final emoji = RegExp(
    r'[\u{1F000}-\u{1FAFF}\u{2600}-\u{27BF}\u{2B00}-\u{2BFF}\u{23E9}-\u{23FF}]',
    unicode: true,
  );

  for (final idioma in ['pt', 'es', 'fr']) {
    test('textos em $idioma sem emojis', () {
      final arb = jsonDecode(
        File('lib/l10n/app_$idioma.arb').readAsStringSync(),
      ) as Map<String, dynamic>;
      final comEmoji = [
        for (final e in arb.entries)
          if (!e.key.startsWith('@') && emoji.hasMatch('${e.value}')) e.key,
      ];
      expect(comEmoji, isEmpty);
    });
  }
}
