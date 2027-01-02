// Every row the board prints names its element in the reader's language.
//
// Two ways a row could print an English name on an Arabic page, and both were
// live at once. `elementKey` defaulted to the empty string and `elementLabel`
// fell back to the engine's `elementName`, so a row with no key printed English
// and said nothing about being incomplete; and two of the keys the engines do
// hand out - `Pile cap {0}` and `Stair {0}` - had no entry in the dictionary,
// so even a row that carried its key printed the key itself.
//
// The fallback is gone: `elementKey` is required at the call site, so a row
// without a name does not compile. This holds the other half, which the type
// cannot: every key an engine hands out is a key the dictionary answers, in the
// language the page is in.
import 'package:astruct/data/reference_project.dart';
import 'package:astruct/engine/input/text/language.dart';
import 'package:astruct/engine/results/checks_for_model.dart';
import 'package:astruct/l10n/l10n.dart';
import 'package:astruct/state/app_state.dart';
import 'package:flutter_test/flutter_test.dart';

final RegExp _arabic = RegExp(r'[\u0600-\u06FF]');

void main() {
  tearDown(clearLanguageOverride);

  test('every element a row names is named in the reader\'s language', () {
    useLanguageForSession('ar');
    final AppState app = AppState();
    app.openProject(referenceProject());
    final List<ElementCheck> rows = checksForModel(app.reading()!);
    expect(rows, isNotEmpty, reason: 'the reference building made no rows');

    final List<String> bad = <String>[];
    for (final ElementCheck r in rows) {
      expect(r.elementKey, isNotEmpty,
          reason: '${r.elementId} carries no element key');
      final String label = r.elementLabel(trf);
      if (!_arabic.hasMatch(label)) {
        bad.add('${r.elementId}: "$label" from the key "${r.elementKey}"');
      }
    }
    expect(bad, isEmpty,
        reason: 'an element named without an Arabic letter on an Arabic page: '
            'the row prints the engine\'s own words to a reader who does not '
            'read them.\n${bad.toSet().join('\n')}');
  });
}
