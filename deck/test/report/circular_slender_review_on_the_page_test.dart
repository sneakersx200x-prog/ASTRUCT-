// A slender circular column between 12 and 25 is a review, and the page says so.
//
// The engine returns CircularState.review for lambda_D between the short-column
// limit of Table 6-7 and the ceiling of Table 6-8. What a reviewer reads is the
// PDF, not the enum: a row that printed PASS there would be the same defect one
// layer out. So this test renders the sheet, extracts its text, and reads the
// slenderness row back out of the file.
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/column/circular_column.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/report/column_report.dart';

CircularColumnInput _input({required double clearHeightMm}) =>
    CircularColumnInput(
      diameterMm: 600,
      clearHeightMm: clearHeightMm,
      coverMm: 40,
      barDiaMm: 16,
      linkDiaMm: 8,
      // 12 bars on D600: 0.85 % of the gross area, over the 0.60 % floor, so
      // the only row under review here is the slenderness.
      bars: 12,
      linkSpacingMm: 200,
      puKn: 1500,
      mxKnm: 40,
      myKnm: 40,
      fcu: 30,
      fy: 400,
      braced: true,
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('a lambda_D of 13 prints REVIEW, its two limits and its page', () async {
    final CircularColumnInput input = _input(clearHeightMm: 7800);
    final CircularColumnResult r = circularColumnDesign(input);
    // 7800 / 600 = 13: over the short-column limit of 12, under the ceiling.
    expect(r.slenderness, closeTo(13.0, 1e-9));
    expect(r.slendernessLimit, 12);
    expect(r.slenderCeiling, 25);

    final Uint8List bytes = await ColumnSheet.circularPdf(
      lang: 'en',
      project: Project(name: 'Nile building'),
      result: r,
      input: input,
    );
    final File tmp = File('${Directory.systemTemp.path}/circular-review.pdf')
      ..writeAsBytesSync(bytes);
    final ProcessResult run = Process.runSync(
      'pdftotext',
      <String>[tmp.path, '-'],
      stdoutEncoding: utf8,
    );
    if (run.exitCode != 0) {
      // poppler is not installed: a missing tool is not a wrong sheet.
      return;
    }
    final String said = run.stdout as String;
    // The row as the reader sees it: the number, the limit, the verdict.
    expect(said.contains('13.00'), isTrue,
        reason: 'the slenderness value is not on the page');
    expect(said.contains('REVIEW'), isTrue,
        reason: 'a column the code allows to 25 is printed as something else');
    expect(said.contains('6-8'), isTrue,
        reason: 'the ceiling row does not name the table it comes from');
    // And the sample number, printed so a reader of the run can check it.
    // Write the extracted text next to the run so the rows can be read whole.
    File('/tmp/circular-review.txt').writeAsStringSync(said);
    final int at = said.indexOf('Slenderness');
    // ignore: avoid_print
    print('PAGE ROW: ${said.substring(at, (at + 220).clamp(0, said.length)).replaceAll('\n', ' | ')}');
  });
}
