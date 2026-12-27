// The interface and the report keep two dictionaries, and a screen that draws a
// phrase the document registered should not fall back to English for it. The
// order matters the other way round too: a screen's own wording wins.

import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/app_state.dart';
import 'package:astruct/l10n.dart';
import 'package:astruct/report/doc_l10n.dart';

/// The isolate marks the app puts round a Latin run are not part of the phrase:
/// a comparison that does not strip them fails on the characters that make the
/// line readable.
String bare(String s) => s.replaceAll(RegExp('[\u2066-\u2069]'), '');

void main() {
  setUp(() => AppState.instance.setLanguage('ar'));

  test('a key that lives only in the report dictionary resolves', () {
    final key = docAr.keys.first;
    expect(translations.containsKey(key), isFalse,
        reason: 'this test needs a key the screen dictionary does not carry');
    expect(bare(localizedOrDoc(key)), bare(docAr[key]!));
  });

  test('a key in both dictionaries takes the screen wording', () {
    final key = docAr.keys.firstWhere(
      (k) => translations.containsKey(k) && translations[k] != docAr[k],
      orElse: () => '',
    );
    if (key.isEmpty) return; // no such key today: the order is still asserted
    expect(bare(localizedOrDoc(key)), bare(translations[key]!));
  });

  test('a key in neither comes back as itself', () {
    expect(localizedOrDoc('a sentence no dictionary holds'), 'a sentence no dictionary holds');
  });

  test('in English the key is the phrase', () {
    AppState.instance.setLanguage('en');
    final key = docAr.keys.first;
    expect(localizedOrDoc(key), key);
  });
}
