// No Arabic label with an English sentence behind it, on an Arabic page.
//
// The grouped row printed "طريقة: the storey forces run delivers" - a
// translated label, a colon, and an untranslated body - which is not a sentence
// in either language. That shape is asserted at zero here. The wider count of
// rows whose note or source is still English on an Arabic page is pinned and may
// only shrink; it is 77 of 540 on this head, behind 8 distinct sentences (7
// notes and 1 source line), and every one of them is work, not a decision.
import 'package:astruct/data/reference_project.dart';
import 'package:astruct/engine/input/text/language.dart';
import 'package:astruct/engine/results/check_text.dart';
import 'package:astruct/engine/results/checks_for_model.dart';
import 'package:astruct/state/app_state.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('no Arabic label carries an English body, and the English set shrinks',
      () {
    useLanguageForSession('ar');
    final AppState app = AppState(webFonts: false);
    app.openProject(referenceProject());
    addTearDown(app.dispose);
    addTearDown(clearLanguageOverride);

    final List<ElementCheck> rows = checksForModel(app.reading()!);
    // A label in Arabic, a colon, then Latin words: the mixed line.
    final RegExp mixed = RegExp(r'[\u0600-\u06FF]+\s*:\s*[\u2066\u2069]*\s*[A-Za-z]{3,}');
    final List<String> offenders = <String>[];
    var englishRows = 0;
    for (final ElementCheck r in rows) {
      final CheckText t = CheckText.of(r.check);
      final String line = '${t.note} ${t.source}';
      if (mixed.hasMatch(line)) offenders.add('${r.elementId}/${r.check.id}: $line');
      final String stripped = line
          .replaceAll(RegExp(r'[0-9]+([.,][0-9]+)*'), ' ')
          .replaceAll(RegExp(r'[\u2066\u2069\u200e\u200f]'), ' ')
          .replaceAll(
            RegExp(r'\b(ECP|kNm|kN|mm2|mm|MPa|Eq|Table|item|p|NO|SOURCE|'
                r'P_u|Mu|beta|X|Y|H0|H|fy|fcu|As|Pu|Md|frame|stair|Stair|'
                r'C1|G1)\b'),
            ' ',
          );
      if (RegExp(r'[A-Za-z]{3,}').hasMatch(stripped)) englishRows++;
    }

    expect(offenders, isEmpty,
        reason: 'an Arabic label with an English body: ${offenders.take(3)}');

    // Measured on this head: 77 of 540, behind 8 distinct sentences. It may
    // fall, never rise - a change that raises it is the wrong change.
    expect(englishRows, lessThanOrEqualTo(77),
        reason: 'rows still carrying English on an Arabic page: $englishRows '
            'of ${rows.length}, and the recorded ceiling is 77');
  });
}
