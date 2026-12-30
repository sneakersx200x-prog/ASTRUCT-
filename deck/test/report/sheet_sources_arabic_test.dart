// Every sentence a sheet prints is a sentence it can print in the sheet's
// language.
//
// A footing sheet came out with Arabic headings and an English column of
// sources under them: "from the allowable bearing pressure", "the pad only". A
// sheet is handed to somebody else; a table whose words are in two languages is
// not a sheet that was translated, it is a sheet that was half translated.
//
// The test asks the engine for the rows the sheet can print and holds every
// label and every source against the dictionary. It does not check that the
// translation is good - a test cannot - only that there is one.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/column/column_engine.dart';
import 'package:astruct/engine/design/column/effective_length.dart';
import 'package:astruct/engine/design/foundation/footing_engine.dart';
import 'package:astruct/report/column_report.dart';
import 'package:astruct/report/doc_l10n.dart';
import 'package:astruct/report/footing_report.dart';
import '../fixtures/cover_fixture.dart';

void main() {
  /// Every label and every source in [rows] that the dictionary cannot print in
  /// Arabic.
  Set<String> missing(Iterable<(String, String, String, String, String)> rows) {
    final Set<String> out = <String>{};
    for (final (String label, _, _, String source, _) in rows) {
      if (docSentenceArabic(label) == null) out.add(label);
      if (source.trim().isNotEmpty && docSentenceArabic(source) == null) {
        out.add(source);
      }
    }
    return out;
  }

  final FootingsDesign footings = FootingsDesign(
    FootingsConfig(
qAllow: 200, foundingDepth: 1.5, fcu: 30, fy: 400, serviceRatio: 1.45,
      soilDensity: 18,
      concreteDensity: 25,
    ),
    <FootingInput>[
      const FootingInput(
        code: 'F1',
        type: FootingType.interior,
        puKN: 1500,
        deadKN: null,
        columnBMm: 400,
        columnHMm: 400,
        mxKNm: 40,
        myKNm: 30,
      ),
    ],
  );

  final ColumnsDesign columns = ColumnsDesign(
    ColumnsConfig(
    brace: BraceState.unbraced,coverMm: testCoverMm, 
      fcu: 30,
      fy: 400,
      topEndCase: ColumnEndCase.two,
      bottomEndCase: ColumnEndCase.one,
    ),
    <ColumnLocation>[
      const ColumnLocation(
        id: 1,
        xIndex: 0,
        yIndex: 0,
        type: ColumnType.interior,
        reactionKN: 1500,
        deadKN: null,
        baseDeadKN: null,
        mxKNm: 60,
        myKNm: 40,
      ),
    ],
  );

  test('the footing sheet can print every row in Arabic', () {
    expect(missing(FootingSheet.rows(footings.results.first, barDiaMm: 16)),
        isEmpty);
  });

  test('the column sheet can print every row in Arabic', () {
    expect(missing(ColumnSheet.rows(columns.groups.first)), isEmpty);
  });

  test('a sentence with the engine\'s numbers in it is still translated', () {
    // The dictionary holds the sentence with its numbers cut to {}, and the
    // numbers go back in: without that the sheet printed the braces, and with
    // the spaces canonised away it printed "الثقب357".
    final String? ar = docSentenceArabic('punching 357, shear 281, flexure 226');
    expect(ar, isNotNull);
    expect(ar, contains('357'));
    expect(ar, contains('226'));
    expect(ar, isNot(contains('{}')));
    expect(ar, isNot(contains('punching')));
  });
}
