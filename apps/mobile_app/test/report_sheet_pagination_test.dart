// The sheets that paginate: the rows the design has are the rows the paper has.
//
// The footings table prints a row per footing and grows with the model. Measured
// on the real page on 2026-12-26: nineteen rows fit and twenty do not - twenty
// needs 546.0 pt against the 540.2 pt the flow has, 5.8 pt over - so the table
// splits at nineteen and the member's sheet count comes from the design.
//
// This is the proof, not a golden: it fails if a row is missing from the paper.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/footing_engine.dart';
import 'package:astruct/report/doc_l10n.dart';
import 'package:astruct/report/footing_pdf.dart';

FootingsDesign _many(int n) => FootingsDesign(sampleFootingsConfig, [
  for (var i = 0; i < n; i++)
    FootingInput(
      code: 'F${i + 1}',
      type: FootingType.of(3),
      puKN: 1041.055854985,
      columnBMm: 450.0,
      columnHMm: 450.0,
      mxKNm: 31.254114583,
      myKNm: 50.164336458,
      dowelCount: 8,
    ),
]);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('every footing row reaches a sheet, and the sheets are the expected ones', () async {
    // 19 rows is what the page holds; 20 is the row that used to overflow it and
    // 40 is a model the set has to print without losing anything.
    const expected = {19: 2, 20: 3, 40: 4};
    for (final lang in [DocLang.english, DocLang.arabic]) {
      for (final entry in expected.entries) {
        final n = entry.key;
        final report = FootingPdfReport(
          lang: lang,
          projectName: 'pagination',
          revision: 'A',
          date: DateTime(2026, 12, 26),
          design: _many(n),
          isDemo: false,
        );
        expect(
          report.sheetCount,
          entry.value,
          reason: '$n footings take ${entry.value} sheets on the $lang set',
        );
        final bytes = await report.build();
        final file = File('/tmp/pagination-$lang-$n.pdf')
          ..writeAsBytesSync(bytes);
        final text = Process.runSync('pdftotext', [
          '-layout',
          file.path,
          '-',
        ]).stdout.toString();
        final missing = [
          for (var i = 1; i <= n; i++)
            // The Arabic sheet sets each cell with its own direction run, so the
            // code comes out followed by a bidi control and not by a space: the
            // boundary is "not another digit", which holds in both languages.
            if (!RegExp('F$i(?!\\d)').hasMatch(text)) 'F$i',
        ];
        expect(
          missing,
          isEmpty,
          reason: 'a footing row was dropped on the $lang sheet at $n',
        );
      }
    }
  }, timeout: const Timeout(Duration(minutes: 5)));
}
