// The drawing's floor is a number, and the sheet cannot go under it.
//
// It was 150 on `deck-main` and 112 here, lowered the first time a sheet did not
// fit. That is the move that hides the overflow and shrinks the drawing in the
// same stroke, so the number lives in one place and this file holds it: a sheet
// that lowers it to fit fails here even though it prints.
import 'package:flutter_test/flutter_test.dart';
import 'package:pdf/widgets.dart' as pw;

import 'package:astruct/report/report_fonts.dart';
import 'package:astruct/report/report_shell.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late ReportFonts fonts;
  setUpAll(() async => fonts = await ReportFonts.load());

  pw.Page page({required double floor}) => ReportShell.page(
    f: fonts,
    lang: 'en',
    member: 'member',
    subtitle: 'subtitle',
    projectName: 'project',
    revision: 'A',
    date: DateTime(2026, 12, 27),
    isDemo: false,
    meta: const <(String, String)>[('Key', 'Value')],
    flow: const <pw.Widget>[],
    drawing: (double h) => pw.SizedBox(height: h),
    note: 'a note',
    documentTitle: 'a sheet',
    minDrawingHeight: floor,
    sheetNumber: 1,
    sheetCount: 1,
  );

  test('the floor is 150 pt, in one place', () {
    expect(ReportShell.kMinDrawingHeightPt, 150);
  });

  test('the tag column is a ceiling, not a fixed width', () {
    // A fixed 66 pt column takes 66 points off the source on every row on the
    // sheet, including the rows whose tag is short. The badge gets a maximum
    // and takes its own width under it.
    final pw.Widget row = ReportShell.row(
      fonts,
      'en',
      'Bar S1',
      '12',
      'mm',
      'top bars',
      'ARITHMETIC ONLY',
    );
    final pw.Widget? badge = (row as pw.Padding).child;
    final pw.Row r = badge! as pw.Row;
    final pw.Widget last = r.children.last;
    expect(last, isA<pw.ConstrainedBox>());
    expect((last as pw.ConstrainedBox).constraints.maxWidth, 66);
    expect(last.constraints.minWidth, 0);
  });

  test('the sheet that cannot reach the floor refuses, it does not shrink', () {
    // The end-to-end side of this number lives in `arabic_page_gate_test.dart`:
    // the Arabic slab sheet is built at the real floor, and it failed at 129,
    // 144 and 149 pt of drawing room until the room came from the blocks above
    // the drawing instead of from the floor. That is the green-by-refusing this
    // file holds the number for - if the floor is ever lowered to make that
    // sheet pass, this test fails first and names the number that moved.
    expect(ReportShell.kMinDrawingHeightPt, 150);
  });
}
