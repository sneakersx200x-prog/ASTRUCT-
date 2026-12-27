import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// A dictionary key is an address, not a sentence in one language: the engine
/// looks a row up by it, so it must not change when the Arabic wording does.
/// Arabic belongs in the value. A key that starts with Arabic is displayed text
/// that was pasted in as a key, and it breaks the moment someone edits it.
///
/// Clause addresses inside a key are allowed: `جدول 2-28`, `item ب`, `[4-56-هـ]`
/// are addresses and print untranslated.
void main() {
  final source = File('lib/engine/input/text/l10n.dart').readAsStringSync();
  final entry = RegExp(r"^  '((?:[^'\\]|\\.)*)'\s*:", multiLine: true);
  final arabic = RegExp('[\u0600-\u06FF]');

  test('no dictionary key starts with Arabic', () {
    final bad = <String>[];
    for (final m in entry.allMatches(source)) {
      final key = m.group(1)!;
      if (RegExp('^\\s*[\u0600-\u06FF]').hasMatch(key)) bad.add(key);
    }
    expect(
      bad,
      isEmpty,
      reason:
          'these keys are Arabic text used as keys; keep an English key and '
          'put the Arabic in the value:\n${bad.map((k) => '  $k').join('\n')}',
    );
  });

  // A parenthetical Arabic term inside an English key - (أصل تفصيل) - is not a
  // key written in Arabic, so it is not this guard's business; the three that
  // carry one are reported to the maintainer rather than rewritten here.
}
