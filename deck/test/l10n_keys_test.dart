import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// A dictionary key is an address, not a sentence in one language: the engine
/// looks a row up by it, so it must not change when the Arabic wording does.
/// Arabic belongs in the value. A key that starts with Arabic is displayed text
/// that was pasted in as a key, and it breaks the moment someone edits it.
///
/// Clause addresses inside a key are allowed: `جدول 2-28`, `item ب`, `[4-56-هـ]`
/// are addresses and print untranslated.
/// What may stay Arabic inside a key: a clause address, never words.
///
/// `جدول 2-28`, `item ب`, `[4-56-هـ]` and a bare address such as
/// `6-2-1-3-4-أ p.6-9`. The letter suffix on a bare address is one Arabic
/// letter and part of the numbering, not a word: the clause itself is called
/// 6-2-1-3-4-أ. The alternative does not reach any other Arabic, so a key
/// holding `من المقطع` still fails.
final RegExp _address = RegExp(
  '(جدول\\s*[0-9\u0660-\u0669\\u2066-\\u2069\\s-]+)'
  '|(item\\s+[\u0621-\u064A])'
  '|(\\[[0-9-]+-[\u0621-\u064A])'
  '|([0-9]+(?:-[0-9]+)+(?:-[\u0621-\u064A])?(?:\\s*p\\.[0-9-]+)?)',
);

void main() {
  final source = File('lib/l10n/l10n.dart').readAsStringSync();
  final entry = RegExp(r"^  '((?:[^'\\]|\\.)*)'\s*:", multiLine: true);
  final arabic = RegExp('[\u0600-\u06FF]');

  test('the only Arabic left in keys is a clause address', () {
    // An address prints untranslated: جدول 2-28, item ب, [4-56-هـ]. Anything
    // else in Arabic inside a key is displayed text that will break when the
    // Arabic is edited.
    final address = _address;
    final bad = <String>[];
    for (final m in entry.allMatches(source)) {
      final key = m.group(1)!;
      if (!arabic.hasMatch(key)) continue;
      // A tatweel and Arabic-Indic digits are part of an address, not words.
      final rest = key
          .replaceAll(address, '')
          .replaceAll(RegExp('[\u0640\u0660-\u0669]'), '');
      if (arabic.hasMatch(rest)) bad.add(key);
    }
    expect(bad, isEmpty, reason: 'Arabic that is not an address:\n$bad');
  });

  test('the address shape takes a letter suffix, and still refuses a word', () {
    expect(_address.hasMatch('6-2-1-3-4-أ p.6-9'), isTrue);
    expect(_address.hasMatch('the minimum is 0.8% من المقطع'), isFalse);
  });
}
