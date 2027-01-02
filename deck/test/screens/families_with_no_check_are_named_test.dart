// A family the engine decided nothing about is named on the verification page.
//
// The header counts rows, so a family with no design is one `notComputed` row
// among five hundred: on a project whose column design was refused the page
// read «184 passed · 501 rows in all · 2 not computed», and the two rows that
// said the columns were never designed sat inside a count that read as a clean
// building. The family that failed was the one thing the header could not say
// in words.
//
// The reason is the row's own sentence - `fillInEn` names the field that closes
// the gap - so the header points at the page that fixes it rather than at a
// number.
import 'package:astruct/data/reference_project.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/text/language.dart';
import 'package:astruct/engine/results/checks_for_model.dart';
import 'package:astruct/l10n/l10n.dart';
import 'package:astruct/screens/results/verification_screen.dart';
import 'package:astruct/state/app_state.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  tearDown(clearLanguageOverride);

  test('a family with no decided row is named, with the field that closes it',
      () {
    useLanguageForSession('ar');
    final Project p = referenceProject();
    // The refusal `cover_not_entered_test` holds: a cover the project does not
    // hold, so no column is designed and every column row is `notComputed`.
    p.setValue('cover', 'column', null);
    final AppState app = AppState();
    app.openProject(p);
    final List<ElementCheck> rows = checksForModel(app.reading()!);
    expect(rows, isNotEmpty);

    final List<({String name, String reason})> absent = familiesWithNoChecks(rows);
    final String columns = tr('Columns');
    // The name is the reader's word, not the key the engine hands out: a header
    // that prints `Columns` on an Arabic page is the same defect one level up.
    expect(absent.map((({String name, String reason}) a) => a.name),
        isNot(contains('Columns')),
        reason: 'the family was named with the key, not in the reader\'s words');

    final List<({String name, String reason})> named =
        absent.where((({String name, String reason}) a) => a.name == columns).toList();
    expect(named, hasLength(1),
        reason: 'the columns were not designed and the header did not say so');
    expect(named.single.reason, isNotEmpty,
        reason: 'a family named without the reason is a word, not an answer');
    expect(named.single.reason, contains(tr('the concrete cover')),
        reason: 'the reason is the row\'s own sentence, and it names the field '
            'that closes the gap');
  });
}
